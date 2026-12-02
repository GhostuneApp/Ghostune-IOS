import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @Query(sort: \TTCollection.createdAt, order: .reverse) private var collections: [TTCollection]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var creatingPlaylist = false
    @State private var newPlaylistName = ""
    @State private var collectionToDelete: TTCollection?
    @State private var playlistToDelete: Playlist?

    private let columns = [
        GridItem(.flexible(), spacing: 14, alignment: .top),
        GridItem(.flexible(), spacing: 14, alignment: .top),
    ]

    var body: some View {
        let byID = Dictionary(tracks.map { ($0.videoID, $0) }, uniquingKeysWith: { a, _ in a })

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if library.isDownloading {
                    DownloadBanner()
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Theme.card, in: .rect(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal)
                        .padding(.bottom, 12)
                }

                if tracks.isEmpty && collections.isEmpty && playlists.isEmpty && !library.isDownloading {
                    EmptyLibrary { showAdd = true }
                } else {
                    shortcuts
                    collectionsSection(byID)
                    playlistsSection(byID)
                }
            }
            .padding(.bottom, 40)
        }
        .themedBackground()
        .navigationTitle("Bibliothèque")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Réglages")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showAdd = true } label: { Label("Collection TikTok", systemImage: "link") }
                    Button { newPlaylistName = ""; creatingPlaylist = true } label: { Label("Playlist", systemImage: "music.note.list") }
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("Ajouter")
            }
        }
        .sheet(isPresented: $showAdd) { AddCollectionSheet().hapticButtonStyle(.automatic) }
        .sheet(isPresented: $showSettings) { SettingsView().hapticButtonStyle(.automatic) }
        .alert("Nouvelle playlist", isPresented: $creatingPlaylist) {
            TextField("Nom", text: $newPlaylistName)
            Button("Annuler", role: .cancel) {}
            Button("Créer") { library.createPlaylist(named: newPlaylistName) }
        }
        .confirmationDialog(
            "Supprimer « \(collectionToDelete?.title ?? "") » ?",
            isPresented: Binding(get: { collectionToDelete != nil }, set: { if !$0 { collectionToDelete = nil } }),
            titleVisibility: .visible,
            presenting: collectionToDelete
        ) { c in
            Button("Supprimer la collection", role: .destructive) {
                player.forget(ids: Set(c.trackIDs))
                library.delete(c)
            }
        }
        .confirmationDialog(
            "Supprimer « \(playlistToDelete?.name ?? "") » ?",
            isPresented: Binding(get: { playlistToDelete != nil }, set: { if !$0 { playlistToDelete = nil } }),
            titleVisibility: .visible,
            presenting: playlistToDelete
        ) { p in
            Button("Supprimer la playlist", role: .destructive) { library.delete(p) }
        }
    }

    // MARK: - Shortcuts (Titres likés, Tous les sons, Écoutés récemment)

    private var shortcuts: some View {
        VStack(spacing: 0) {
            ShortcutRow(symbol: "heart", title: "Titres likés",
                        detail: "\(tracks.filter(\.isFavorite).count)") { FavoritesView() }
            Divider().padding(.leading, 58)
            ShortcutRow(symbol: "music.note", title: "Tous les sons",
                        detail: "\(tracks.filter { $0.status == .done }.count)") { AllTracksView() }
            Divider().padding(.leading, 58)
            ShortcutRow(symbol: "clock.arrow.circlepath", title: "Écoutés récemment", detail: nil) { RecentlyPlayedView() }
            Divider().padding(.leading, 58)
        }
    }

    // MARK: - Collections

    @ViewBuilder
    private func collectionsSection(_ byID: [String: Track]) -> some View {
        SectionTitle(title: "Collections TikTok", busy: library.isAutoSyncing)

        if collections.isEmpty {
            EmptyShelfPrompt(text: "Colle le lien d'une collection TikTok publique : Spooky garde tous ses sons hors ligne.",
                             action: "Ajouter une collection") { showAdd = true }
        } else {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(collections) { c in
                    let items = c.trackIDs.compactMap { byID[$0] }
                    let done = items.filter { $0.status == .done }.count
                    let key = ListRoute.collection(c.sourceURL).contextKey
                    NavigationLink { CollectionView(collection: c) } label: {
                        ShelfCell(
                            title: c.title,
                            detail: done == items.count ? sonsLabel(items.count) : "\(done)/\(items.count) téléchargés",
                            progress: done == items.count || items.isEmpty ? nil : Double(done) / Double(items.count),
                            isPlaying: player.isPlaying && player.contextKey == key
                        ) { side in
                            ListCover(cover: c.coverURL, urls: items.prefix(8).map(\.artworkURL), size: side, corner: 8)
                        }
                    }
                    .buttonStyle(ShelfPressStyle())
                    .contextMenu {
                        playActions(items, context: key)
                        Divider()
                        Button(role: .destructive) { collectionToDelete = c } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: - Playlists

    @ViewBuilder
    private func playlistsSection(_ byID: [String: Track]) -> some View {
        SectionTitle(title: "Playlists", busy: false)

        if playlists.isEmpty {
            EmptyShelfPrompt(text: "Mélange les sons de plusieurs collections dans une même liste.",
                             action: "Créer une playlist") { newPlaylistName = ""; creatingPlaylist = true }
        } else {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(playlists) { p in
                    let items = p.trackIDs.compactMap { byID[$0] }
                    let key = ListRoute.playlist(p.createdAt.timeIntervalSinceReferenceDate).contextKey
                    NavigationLink { PlaylistView(playlist: p) } label: {
                        ShelfCell(
                            title: p.name,
                            detail: sonsLabel(p.trackIDs.count),
                            progress: nil,
                            isPlaying: player.isPlaying && player.contextKey == key
                        ) { side in
                            ListCover(cover: p.coverURL, urls: items.prefix(8).map(\.artworkURL), size: side, corner: 8)
                        }
                    }
                    .buttonStyle(ShelfPressStyle())
                    .contextMenu {
                        playActions(items, context: key)
                        Divider()
                        Button(role: .destructive) { playlistToDelete = p } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    @ViewBuilder
    private func playActions(_ items: [Track], context: String) -> some View {
        let playable = items.filter { $0.status == .done }.compactMap(\.playable)
        if !playable.isEmpty {
            Button { player.play(playable, shuffled: false, context: context) } label: { Label("Lire", systemImage: "play.fill") }
            Button { player.play(playable, shuffled: true, context: context) } label: { Label("Lecture aléatoire", systemImage: "shuffle") }
        }
    }
}

// MARK: - Library building blocks

/// Plain list row: lavender glyph, title, trailing count and chevron (Apple Music library style).
private struct ShortcutRow<Destination: View>: View {
    let symbol: String
    let title: String
    let detail: String?
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink { destination() } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28)
                Text(title).font(.body).foregroundStyle(.primary)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).font(.body.monospacedDigit()).foregroundStyle(Theme.textSecondary)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 54)
            .padding(.horizontal)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
    }
}

private struct SectionTitle: View {
    let title: String
    let busy: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.title2.bold())
            if busy { ProgressView().controlSize(.small).accessibilityLabel("Synchronisation") }
            Spacer()
        }
        .padding(.horizontal)
        .padding(.top, 30)
        .padding(.bottom, 12)
    }
}

/// A square cover with its title and count underneath: one item of a library shelf.
private struct ShelfCell<Cover: View>: View {
    let title: String
    let detail: String
    let progress: Double?
    let isPlaying: Bool
    @ViewBuilder let cover: (CGFloat) -> Cover

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { GeometryReader { g in cover(g.size.width) } }
                .overlay(alignment: .bottom) {
                    if let progress {
                        ProgressBar(value: progress).padding(8)
                    }
                }

            HStack(spacing: 5) {
                if isPlaying {
                    Image(systemName: "waveform")
                        .font(.caption.weight(.semibold))
                        .symbolEffect(.variableColor.iterative)
                        .foregroundStyle(Theme.accent)
                }
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isPlaying ? Theme.accent : .primary)
                    .lineLimit(1)
            }
            .padding(.top, 8)

            Text(detail)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Thin download progress laid on the bottom of a cover.
private struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.55))
                Capsule().fill(Theme.accent).frame(width: max(4, g.size.width * value))
            }
        }
        .frame(height: 4)
        .animation(.easeOut(duration: 0.3), value: value)
    }
}

/// One line of context and one action, when a shelf has nothing on it yet.
private struct EmptyShelfPrompt: View {
    let text: String
    let action: String
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onTap) {
                Label(action, systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Theme.row, in: .capsule)
            }
            .hapticButtonStyle(.plain)
            .buttonHaptic(.light)
        }
        .padding(.horizontal)
    }
}

private struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Theme.card : .clear)
    }
}

private struct ShelfPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}

struct DownloadBanner: View {
    @Environment(LibraryManager.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ProgressView().controlSize(.small)
                Text("Spooky télécharge… \(min(library.doneInRun + 1, library.totalInRun))/\(library.totalInRun)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            if let t = library.currentTitle {
                Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            ProgressView(value: Double(library.doneInRun), total: Double(max(library.totalInRun, 1)))
                .tint(Theme.accent)
            Text("Garde Ghostune ouverte pendant que Spooky travaille.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

struct EmptyLibrary: View {
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image("Spooky")
                .resizable()
                .frame(width: 110, height: 110)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .shadow(color: .purple.opacity(0.5), radius: 20, y: 8)
            Text("Spooky attend ses premiers sons 👻").font(.title2.bold()).multilineTextAlignment(.center)
            Text("Dans TikTok, ouvre une collection publique de tes favoris, touche **Partager → Copier le lien**, puis colle-le ici.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(action: onAdd) {
                Label("Ajouter une collection", systemImage: "plus").font(.headline).padding(.horizontal, 8)
            }
            .hapticButtonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 60)
    }
}

struct AddCollectionSheet: View {
    @Environment(LibraryManager.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var phase: Phase = .idle
    @FocusState private var fieldFocused: Bool

    enum Phase: Equatable {
        case idle, loading, success(Int, String), failure(String)
    }

    /// What the pasted link looks like (for the preview card).
    private var detected: (icon: String, title: String, subtitle: String)? {
        let t = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.contains("tiktok.com") else { return nil }
        if let c = LibraryManager.parseCollection(t) {
            return ("rectangle.stack.fill", c.title.isEmpty ? "Collection" : c.title, "Collection de @\(c.owner)")
        }
        if t.contains("/video/") { return ("play.rectangle.fill", "Vidéo TikTok", "Un seul son") }
        if t.contains("vm.tiktok") || t.contains("vt.tiktok") { return ("link", "Lien de partage TikTok", "Spooky va l'ouvrir") }
        return ("link", "Lien TikTok", t)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    switch phase {
                    case .loading:
                        loadingView
                    case .success(let n, let title):
                        successView(n, title)
                    default:
                        form
                    }
                }
                .padding(20)
                .animation(.spring(duration: 0.45), value: phase)
            }
            .scrollDismissesKeyboard(.interactively)
            .themedBackground()
            .navigationTitle("Nouvelle collection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }.disabled(phase == .loading)
                }
            }
            .interactiveDismissDisabled(phase == .loading)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Form

    private var form: some View {
        VStack(spacing: 22) {
            VStack(spacing: 10) {
                Image("Spooky")
                    .resizable().frame(width: 76, height: 76)
                    .clipShape(.rect(cornerRadius: 18, style: .continuous))
                    .shadow(color: Theme.accent.opacity(0.5), radius: 16, y: 6)
                Text("Donne un lien à Spooky").font(.title2.bold())
                Text("Il récupère tous les sons de ta collection et les garde hors ligne 👻")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }

            // Paste: no iOS permission prompt with PasteButton
            PasteButton(payloadType: String.self) { strings in
                guard let s = strings.first else { return }
                Task { @MainActor in
                    link = s
                    Haptics.play(.success)
                    if s.contains("tiktok.com") { await add() }
                }
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Theme.accent)
            .labelStyle(.titleAndIcon)

            HStack(spacing: 10) {
                Image(systemName: "link").foregroundStyle(.secondary)
                TextField("ou colle le lien ici…", text: $link)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .focused($fieldFocused)
                    .onSubmit { Task { await add() } }
                if !link.isEmpty {
                    Button { link = ""; phase = .idle } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .hapticButtonStyle(.plain)
                }
            }
            .padding(14)
            .background(Theme.card, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(fieldFocused ? Theme.accent : .clear, lineWidth: 1.5))

            if let d = detected {
                HStack(spacing: 12) {
                    Image(systemName: d.icon)
                        .font(.title3).foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Theme.gradient, in: .rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.title).font(.headline).lineLimit(1)
                        Text(d.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { Task { await add() } } label: {
                        Text("Ajouter").font(.subheadline.weight(.bold)).padding(.horizontal, 6)
                    }
                    .hapticButtonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .buttonHaptic(.medium)
                }
                .padding(12)
                .background(Theme.card, in: .rect(cornerRadius: 16))
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if case .failure(let msg) = phase {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(msg).font(.subheadline)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 14))
                .transition(.opacity)
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("Comment trouver le lien").font(.headline)
                step(1, "Dans TikTok, va sur ton **Profil → Favoris → Collections**.")
                step(2, "Ouvre la collection, touche **⋯ → Gérer** et mets-la en **Public**.")
                step(3, "Touche **Partager → Copier le lien**, puis reviens ici et touche **Coller**.")
                Label("Un lien de vidéo seule marche aussi.", systemImage: "lightbulb.fill")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card, in: .rect(cornerRadius: 18))
        }
        .animation(.spring(duration: 0.35), value: detected?.title)
    }

    private func step(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.subheadline.bold()).foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Theme.accent, in: .circle)
            Text(text).font(.subheadline)
            Spacer(minLength: 0)
        }
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: 18) {
            Image("Spooky")
                .resizable().frame(width: 110, height: 110)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.6), radius: 24, y: 8)
                .phaseAnimator([0.0, 1.0]) { v, p in
                    v.offset(y: p == 0 ? -6 : 6).rotationEffect(.degrees(p == 0 ? -3 : 3))
                } animation: { _ in .easeInOut(duration: 0.9) }
            Text("Spooky lit ta collection…").font(.title3.bold())
            Text("Ça prend quelques secondes.").font(.subheadline).foregroundStyle(.secondary)
            ProgressView().tint(Theme.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    private func successView(_ n: Int, _ title: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Theme.gradient)
                .symbolEffect(.bounce, value: n)
            Text("\(sonsLabel(n)) trouvé\(n > 1 ? "s" : "") !").font(.title2.bold())
            Text("« \(title) » est ajoutée. Spooky télécharge les sons en arrière-plan.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }

    private func add() async {
        guard phase != .loading, !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        fieldFocused = false
        phase = .loading
        do {
            let c = try await library.addCollection(link: link)
            phase = .success(c.trackIDs.count, c.title)
            Haptics.play(.success)
            try? await Task.sleep(for: .seconds(1.4))
            dismiss()
        } catch {
            phase = .failure(error.localizedDescription)
            Haptics.play(.warning)
        }
    }
}
