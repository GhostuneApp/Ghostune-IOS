import PhotosUI
import SwiftUI

/// Spotify-like editor for a collection or a playlist: cover, title, order, remove sounds.
struct EditListView: View {
    let kind: String                       // "collection" / "playlist" (for wording)
    let initialTitle: String
    let coverURL: URL?
    let tracks: [Track]
    let onSave: (_ title: String, _ cover: CoverChange, _ orderedIDs: [String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var items: [Track] = []
    @State private var cover: CoverChange = .keep
    @State private var pickedImage: UIImage?
    @State private var photo: PhotosPickerItem?
    @State private var showPicker = false
    @FocusState private var titleFocused: Bool

    private var removedCount: Int { tracks.count - items.count }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 18) {
                        coverPreview
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 38, height: 38)
                                    .background(Theme.accent, in: .circle)
                                    .overlay(Circle().stroke(.black, lineWidth: 3))
                                    .offset(x: 8, y: 8)
                            }
                            .onTapGesture { Haptics.play(.light); showPicker = true }
                            .contextMenu { coverMenu }

                        Menu { coverMenu } label: {
                            Text("Changer la pochette").font(.subheadline.weight(.semibold))
                        }

                        TextField("Titre", text: $title)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                            .focused($titleFocused)
                            .submitLabel(.done)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 14)
                            .background(Theme.card, in: .rect(cornerRadius: 12))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .listRowBackground(Theme.row)

                Section {
                    ForEach(items) { t in
                        HStack(spacing: 12) {
                            ArtworkView(url: t.artworkURL, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.displayTitle).lineLimit(1)
                                Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    .onMove { from, to in
                        items.move(fromOffsets: from, toOffset: to)
                        Haptics.play(.selection)
                    }
                    .onDelete { offsets in
                        items.remove(atOffsets: offsets)
                        Haptics.play(.warning)
                    }
                } header: {
                    HStack {
                        Text(sonsLabel(items.count))
                        Spacer()
                        Menu {
                            Button("Titre (A-Z)") { sort { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending } }
                            Button("Artiste (A-Z)") { sort { $0.artist.localizedCaseInsensitiveCompare($1.artist) == .orderedAscending } }
                            Button("Ajouts récents d'abord") { sort { $0.addedAt > $1.addedAt } }
                            Button("Les plus écoutés d'abord") { sort { $0.playCount > $1.playCount } }
                            Button("Inverser l'ordre") { withAnimation { items.reverse() }; Haptics.play(.selection) }
                        } label: {
                            Label("Trier", systemImage: "arrow.up.arrow.down").font(.caption.weight(.semibold))
                        }
                    }
                } footer: {
                    if removedCount > 0 {
                        Text("\(sonsLabel(removedCount)) retiré\(removedCount > 1 ? "s" : "") de cette \(kind). \(kind == "collection" ? "Ils ne reviendront pas à la synchro." : "Ils restent dans ta bibliothèque.")")
                    } else {
                        Text("Fais glisser ≡ pour changer l'ordre, ⊖ pour retirer un son.")
                    }
                }
                .listRowBackground(Theme.row)
            }
            .environment(\.editMode, .constant(.active))
            .themedBackground()
            .navigationTitle("Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        onSave(title, cover, items.map(\.videoID))
                        Haptics.play(.success)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .buttonHaptic(.none)
                }
            }
            .photosPicker(isPresented: $showPicker, selection: $photo, matching: .images)
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        pickedImage = img
                        cover = .set(img)
                        Haptics.play(.success)
                    }
                    photo = nil
                }
            }
            .onAppear {
                title = initialTitle
                items = tracks
            }
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var coverPreview: some View {
        Group {
            if let pickedImage {
                Image(uiImage: pickedImage).resizable().scaledToFill()
                    .frame(width: 200, height: 200)
                    .clipShape(.rect(cornerRadius: 24, style: .continuous))
            } else if case .remove = cover {
                CollectionCover(urls: tracks.map(\.artworkURL), size: 200)
            } else {
                ListCover(cover: coverURL, urls: tracks.map(\.artworkURL), size: 200)
            }
        }
        .shadow(color: Theme.accent.opacity(0.35), radius: 24, y: 10)
    }

    @ViewBuilder
    private var coverMenu: some View {
        Button { showPicker = true } label: { Label("Choisir une photo", systemImage: "photo.on.rectangle") }
        if let first = items.first, let art = first.artworkURL, let img = UIImage(contentsOfFile: art.path) {
            Button {
                pickedImage = img
                cover = .set(img)
            } label: { Label("Utiliser la pochette du 1er son", systemImage: "music.note") }
        }
        if coverURL != nil || pickedImage != nil {
            Button(role: .destructive) {
                pickedImage = nil
                cover = .remove
            } label: { Label("Revenir à la mosaïque", systemImage: "square.grid.2x2") }
        }
    }

    private func sort(by areInOrder: (Track, Track) -> Bool) {
        withAnimation { items.sort(by: areInOrder) }
        Haptics.play(.selection)
    }
}
