import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Query private var tracks: [Track]
    @Query private var collections: [TTCollection]
    @Query private var playlists: [Playlist]

    @State private var version = "…"
    @State private var usingUpdate = false
    @State private var updating = false
    @State private var message: String?
    @State private var confirmDelete = false
    @State private var confirmVideos = false
    @State private var sizes: (sounds: Int64, videos: Int64, artwork: Int64) = (0, 0, 0)
    @AppStorage("autoSync") private var autoSync = true
    @AppStorage(LibraryManager.backgroundKey) private var bgMode = "artwork"
    @AppStorage("home.layout") private var layoutRaw = ""

    private var failed: Int { tracks.filter { $0.status == .failed }.count }
    private var oldAudio: Int { tracks.filter(\.hasOldAudio).count }
    private var total: Int64 { sizes.sounds + sizes.videos + sizes.artwork }

    var body: some View {
        NavigationStack {
            List {
                header
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                // Lecture
                Section("Lecture") {
                    VStack(alignment: .leading, spacing: 12) {
                        SettingsLabel("Fond du lecteur", icon: "play.rectangle.fill", color: .pink)
                        HStack(spacing: 12) {
                            backgroundChoice("artwork", title: "Pochette", icon: "photo.fill")
                            backgroundChoice("video", title: "Vidéo", icon: "play.rectangle.fill")
                        }
                        if bgMode == "video" && library.videosPending > 0 {
                            Label("Spooky télécharge \(library.videosPending) vidéo\(library.videosPending > 1 ? "s" : "")…", systemImage: "arrow.down.circle")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    NavigationLink { EqualizerView() } label: {
                        SettingsLabel("Égaliseur", icon: "slider.vertical.3", color: Theme.accent,
                                      value: player.equalizer.enabled ? player.equalizer.presetName : "Désactivé")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        SettingsLabel("Fondu enchaîné", icon: "wave.3.right", color: .orange,
                                      value: player.crossfade == 0 ? "Désactivé" : "\(Int(player.crossfade)) s")
                        Slider(value: Binding(get: { player.crossfade }, set: { player.crossfade = $0 }), in: 0...10, step: 1)
                            .tint(Theme.accent)
                            .sensoryFeedback(.selection, trigger: player.crossfade)
                    }
                    Toggle(isOn: Binding(get: { player.normalizeVolume }, set: { player.normalizeVolume = $0 })) {
                        SettingsLabel("Égaliser le volume", icon: "speaker.wave.2.fill", color: .green,
                                      subtitle: "Tous les sons au même niveau")
                    }
                    .tint(Theme.accent)
                    NavigationLink { CustomizeHomeView(layoutRaw: $layoutRaw) } label: {
                        SettingsLabel("Personnaliser l'accueil", icon: "square.grid.2x2.fill", color: .indigo)
                    }
                }
                .listRowBackground(Theme.row)

                // Bibliothèque
                Section {
                    Toggle(isOn: $autoSync) {
                        SettingsLabel("Synchro auto à l'ouverture", icon: "arrow.triangle.2.circlepath", color: .blue)
                    }
                    .tint(Theme.accent)
                    .sensoryFeedback(.selection, trigger: autoSync)

                    Button { Task { await library.syncAll() } } label: {
                        HStack {
                            SettingsLabel("Synchroniser maintenant", icon: "icloud.and.arrow.down.fill", color: .teal)
                            if library.isAutoSyncing { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(library.isAutoSyncing || collections.isEmpty)

                    if failed > 0 {
                        Button { library.retryAllFailed() } label: {
                            SettingsLabel("Réessayer les échecs", icon: "arrow.clockwise", color: .orange, value: "\(failed)")
                        }
                    }

                    if oldAudio > 0 {
                        Button { library.redownloadOldAudio() } label: {
                            SettingsLabel("Retélécharger les anciens sons", icon: "waveform.badge.plus", color: .purple, value: "\(oldAudio)")
                        }
                    }
                } header: {
                    Text("Bibliothèque")
                } footer: {
                    Text("Avec la synchro auto, Spooky vérifie tes collections à chaque ouverture (au plus toutes les 30 min) et télécharge les nouveaux sons."
                         + (oldAudio > 0 ? "\n\nLes anciens sons n'ont que la musique : les retélécharger ajoute le son d'origine de la vidéo (voix, bruits…). Ils restent écoutables pendant ce temps." : ""))
                }
                .listRowBackground(Theme.row)

                // Stockage
                Section("Stockage") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))
                                .font(.title2.bold())
                            Text("utilisés").foregroundStyle(.secondary)
                        }
                        StorageBar(parts: [(sizes.sounds, Theme.accent), (sizes.videos, .pink), (sizes.artwork, .blue)])
                            .frame(height: 10)
                        HStack(spacing: 14) {
                            legend("Sons", sizes.sounds, Theme.accent)
                            legend("Vidéos", sizes.videos, .pink)
                            legend("Pochettes", sizes.artwork, .blue)
                        }
                    }
                    .padding(.vertical, 6)

                    if sizes.videos > 0 {
                        Button { confirmVideos = true } label: {
                            SettingsLabel("Supprimer les vidéos", icon: "film.stack", color: .pink,
                                          value: ByteCountFormatter.string(fromByteCount: sizes.videos, countStyle: .file))
                        }
                    }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        SettingsLabel("Tout supprimer", icon: "trash.fill", color: .red)
                    }
                }
                .listRowBackground(Theme.row)

                // Moteur
                Section {
                    LabeledContent {
                        Text(version).monospacedDigit()
                    } label: {
                        SettingsLabel("yt-dlp", icon: "gearshape.2.fill", color: .gray,
                                      subtitle: usingUpdate ? "Version mise à jour" : "Version intégrée")
                    }
                    Button { Task { await update() } } label: {
                        HStack {
                            SettingsLabel("Mettre à jour yt-dlp", icon: "arrow.down.circle.fill", color: .green)
                            if updating { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(updating)
                    if usingUpdate {
                        Button(role: .destructive) {
                            YTDLP.removeUpdatedRelease()
                            message = "Redémarre Ghostune pour revenir à la version intégrée."
                        } label: {
                            SettingsLabel("Revenir à la version intégrée", icon: "arrow.uturn.backward", color: .gray)
                        }
                    }
                    if let message {
                        Label(message, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Moteur de téléchargement")
                } footer: {
                    Text("Si les téléchargements échouent, TikTok a sans doute changé quelque chose : mets à jour yt-dlp puis relance l'app.")
                }
                .listRowBackground(Theme.row)

                Section {
                    Button {
                        dismiss()
                        // The onboarding is a full-screen cover on RootView: let this sheet close first.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            UserDefaults.standard.set(false, forKey: OnboardingView.doneKey)
                        }
                    } label: {
                        SettingsLabel("Revoir l'introduction", icon: "sparkles", color: .purple)
                    }
                }
                .listRowBackground(Theme.row)

                Text("Fait avec 💜 par Spooky")
                    .font(.footnote).foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            .themedBackground()
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
            .task { await refresh() }
            .sensoryFeedback(.selection, trigger: bgMode)
            .confirmationDialog("Supprimer toutes les vidéos de fond ? Les sons restent, et les vidéos se retéléchargeront si le fond Vidéo est activé.",
                                isPresented: $confirmVideos, titleVisibility: .visible) {
                Button("Supprimer les vidéos", role: .destructive) {
                    library.deleteAllVideos()
                    refreshSizes()
                }
            }
            .confirmationDialog("Supprimer toutes les collections, playlists et tous les sons téléchargés ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Tout supprimer", role: .destructive) {
                    player.pause()
                    player.forget(ids: Set(player.queue.map(\.id)))
                    library.deleteEverything()
                    refreshSizes()
                }
            }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 14) {
            Image("Spooky")
                .resizable()
                .frame(width: 84, height: 84)
                .clipShape(.rect(cornerRadius: 20, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.5), radius: 18, y: 6)
            VStack(spacing: 2) {
                Text("Ghostune").font(.title2.bold())
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                stat("\(tracks.filter { $0.status == .done }.count)", "sons")
                stat("\(tracks.filter(\.isFavorite).count)", "likés")
                stat("\(collections.count)", "collections")
                stat("\(playlists.count)", "playlists")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline.monospacedDigit())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.card, in: .rect(cornerRadius: 12))
    }

    private func backgroundChoice(_ tag: String, title: String, icon: String) -> some View {
        let selected = bgMode == tag
        return Button {
            withAnimation(.spring(duration: 0.3)) { bgMode = tag }
            if tag == "video" { library.fetchMissingVideos() }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title2)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(selected ? .white : .secondary)
            .background(selected ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.card), in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? Theme.accent : .clear, lineWidth: 1.5))
        }
        .hapticButtonStyle(.plain)
        .buttonHaptic(.none)
    }

    private func legend(_ label: String, _ bytes: Int64, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text("\(label) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func refreshSizes() {
        sizes = (Storage.bytes(in: Storage.media), Storage.bytes(in: Storage.videos), Storage.bytes(in: Storage.artwork))
    }

    private func refresh() async {
        refreshSizes()
        if let v = try? await YTDLP.version() {
            version = v.version
            usingUpdate = v.path.contains("yt-dlp.zip")
        } else {
            version = "indisponible"
        }
    }

    private func update() async {
        updating = true
        defer { updating = false }
        do {
            try await YTDLP.downloadLatestRelease()
            message = "Nouvelle version téléchargée. Ferme complètement Ghostune et rouvre-la pour l'utiliser."
            Haptics.play(.success)
        } catch {
            message = error.localizedDescription
        }
    }
}

/// iOS-Settings-like row label: colored rounded icon + title (+ optional value / subtitle).
struct SettingsLabel: View {
    let title: String
    let icon: String
    let color: Color
    var value: String? = nil
    var subtitle: String? = nil

    init(_ title: String, icon: String, color: Color, value: String? = nil, subtitle: String? = nil) {
        self.title = title
        self.icon = icon
        self.color = color
        self.value = value
        self.subtitle = subtitle
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color.gradient, in: .rect(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).foregroundStyle(.primary)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            if let value {
                Spacer()
                Text(value).foregroundStyle(.secondary)
            }
        }
    }
}

/// Horizontal stacked bar for the storage breakdown.
struct StorageBar: View {
    let parts: [(Int64, Color)]

    var body: some View {
        GeometryReader { geo in
            let total = max(parts.reduce(0) { $0 + $1.0 }, 1)
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
                    if p.0 > 0 {
                        Capsule().fill(p.1.gradient)
                            .frame(width: max(4, geo.size.width * CGFloat(p.0) / CGFloat(total)))
                    }
                }
                Spacer(minLength: 0)
            }
            .background(Capsule().fill(.white.opacity(0.08)))
            .clipShape(Capsule())
        }
    }
}
