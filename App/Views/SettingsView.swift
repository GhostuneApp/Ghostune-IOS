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
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 8, trailing: 20))

                Section {
                    HStack {
                        SettingsLabel("Fond du lecteur", icon: "square-play")
                        Spacer(minLength: 8)
                        backgroundChoice("artwork", title: "Pochette")
                        backgroundChoice("video", title: "Vidéo")
                    }
                    if bgMode == "video" && library.videosPending > 0 {
                        Label("Spooky télécharge \(library.videosPending) vidéo\(library.videosPending > 1 ? "s" : "")…", lucide: "circle-arrow-down", size: 14)
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    NavigationLink { EqualizerView() } label: {
                        SettingsLabel("Égaliseur", icon: "sliders-vertical",
                                      value: player.equalizer.enabled ? player.equalizer.presetName : "Désactivé")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        SettingsLabel("Fondu enchaîné", icon: "blend",
                                      value: player.crossfade == 0 ? "Désactivé" : "\(Int(player.crossfade)) s")
                        Slider(value: Binding(get: { player.crossfade }, set: { player.crossfade = $0 }), in: 0...10, step: 1)
                            .tint(Theme.accent)
                            .padding(.leading, 40)
                            .sensoryFeedback(.selection, trigger: player.crossfade)
                    }
                    Toggle(isOn: Binding(get: { player.normalizeVolume }, set: { player.normalizeVolume = $0 })) {
                        SettingsLabel("Égaliser le volume", icon: "volume-2", subtitle: "Tous les sons au même niveau")
                    }
                    .tint(Theme.accent)
                    NavigationLink { CustomizeHomeView(layoutRaw: $layoutRaw) } label: {
                        SettingsLabel("Personnaliser l'accueil", icon: "layout-grid")
                    }
                } header: {
                    SectionHeader("Lecture")
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle(isOn: $autoSync) {
                        SettingsLabel("Synchro auto à l'ouverture", icon: "refresh-cw", subtitle: "Au plus toutes les 30 min")
                    }
                    .tint(Theme.accent)
                    .sensoryFeedback(.selection, trigger: autoSync)

                    Button { Task { await library.syncAll() } } label: {
                        HStack {
                            SettingsLabel("Synchroniser maintenant", icon: "cloud-download")
                            if library.isAutoSyncing { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(library.isAutoSyncing || collections.isEmpty)

                    if failed > 0 {
                        Button { library.retryAllFailed() } label: {
                            SettingsLabel("Réessayer les échecs", icon: "rotate-cw", value: "\(failed)")
                        }
                    }

                    if oldAudio > 0 {
                        Button { library.redownloadOldAudio() } label: {
                            SettingsLabel("Retélécharger les anciens sons", icon: "download", value: "\(oldAudio)")
                        }
                    }
                } header: {
                    SectionHeader("Bibliothèque")
                } footer: {
                    if oldAudio > 0 {
                        Text("Les anciens sons n'ont que la musique : les retélécharger ajoute le son d'origine de la vidéo (voix, bruits…). Ils restent écoutables pendant ce temps.")
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))
                                .font(.title3.bold().monospacedDigit())
                            Text("utilisés").font(.subheadline).foregroundStyle(.secondary)
                        }
                        StorageBar(parts: [(sizes.sounds, Theme.accent), (sizes.videos, Theme.secondary), (sizes.artwork, Theme.textSecondary)])
                            .frame(height: 6)
                        HStack(spacing: 12) {
                            legend("Sons", sizes.sounds, Theme.accent)
                            legend("Vidéos", sizes.videos, Theme.secondary)
                            legend("Pochettes", sizes.artwork, Theme.textSecondary)
                        }
                        .minimumScaleFactor(0.8)
                    }
                    .padding(.vertical, 6)

                    if sizes.videos > 0 {
                        Button { confirmVideos = true } label: {
                            SettingsLabel("Supprimer les vidéos", icon: "film",
                                          value: ByteCountFormatter.string(fromByteCount: sizes.videos, countStyle: .file))
                        }
                    }
                    Button { confirmDelete = true } label: {
                        SettingsLabel("Tout supprimer", icon: "trash-2", tint: Theme.danger)
                    }
                } header: {
                    SectionHeader("Stockage")
                }
                .listRowBackground(Theme.card)

                Section {
                    LabeledContent {
                        Text(version).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    } label: {
                        SettingsLabel("yt-dlp", icon: "cog", subtitle: usingUpdate ? "Version mise à jour" : "Version intégrée")
                    }
                    Button { Task { await update() } } label: {
                        HStack {
                            SettingsLabel("Mettre à jour yt-dlp", icon: "circle-arrow-down")
                            if updating { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(updating)
                    if usingUpdate {
                        Button {
                            YTDLP.removeUpdatedRelease()
                            message = "Redémarre Ghostune pour revenir à la version intégrée."
                        } label: {
                            SettingsLabel("Revenir à la version intégrée", icon: "undo-2", tint: Theme.danger)
                        }
                    }
                    if let message {
                        Label(message, lucide: "info", size: 14).font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    SectionHeader("Téléchargements")
                } footer: {
                    Text("Si les téléchargements échouent, TikTok a sans doute changé quelque chose : mets à jour yt-dlp puis relance l'app.")
                }
                .listRowBackground(Theme.card)

                Section {
                    Button {
                        dismiss()
                        // The onboarding is a full-screen cover on RootView: let this sheet close first.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            UserDefaults.standard.set(false, forKey: OnboardingView.doneKey)
                        }
                    } label: {
                        SettingsLabel("Revoir l'introduction", icon: "sparkles")
                    }
                } header: {
                    SectionHeader("À propos")
                }
                .listRowBackground(Theme.card)

                Text("Ghostune \(appVersion) · fait avec 💜 par Spooky")
                    .font(.footnote).foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            .listSectionSpacing(20)
            .themedBackground()
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { LucideIcon("x", size: 18) }
                        .accessibilityLabel("Fermer")
                }
            }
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

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    /// Compact identity line (like a Spotify profile row): Spooky, the app, and what the library holds.
    private var header: some View {
        HStack(spacing: 14) {
            Image("Spooky")
                .resizable()
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text("Ghostune").font(.title3.bold())
                Text(statsLine).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var statsLine: String {
        let done = tracks.filter { $0.status == .done }.count
        let liked = tracks.filter(\.isFavorite).count
        func n(_ v: Int, _ one: String, _ many: String) -> String { "\(v) \(v > 1 ? many : one)" }
        return [n(done, "son", "sons"), n(liked, "liké", "likés"),
                n(collections.count, "collection", "collections"), n(playlists.count, "playlist", "playlists")]
            .joined(separator: " · ")
    }

    /// Two small chips, like the Home filters: the lavender one is the current choice.
    private func backgroundChoice(_ tag: String, title: String) -> some View {
        let selected = bgMode == tag
        return Button {
            withAnimation(.spring(duration: 0.25)) { bgMode = tag }
            if tag == "video" { library.fetchMissingVideos() }
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .medium))
                .foregroundStyle(selected ? Theme.accentInk : .primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(selected ? Theme.accent : Theme.row, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func legend(_ label: String, _ bytes: Int64, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(label) \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))")
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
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

/// Settings row label: a plain Lucide glyph (no coloured tile), title, optional subtitle and trailing value.
struct SettingsLabel: View {
    let title: String
    let icon: String
    var value: String? = nil
    var subtitle: String? = nil
    /// Colours the glyph and title (destructive rows); nil = the usual quiet glyph and white title.
    var tint: Color? = nil

    init(_ title: String, icon: String, value: String? = nil, subtitle: String? = nil, tint: Color? = nil) {
        self.title = title
        self.icon = icon
        self.value = value
        self.subtitle = subtitle
        self.tint = tint
    }

    var body: some View {
        HStack(spacing: 14) {
            LucideIcon(icon, size: 20)
                .foregroundStyle(tint ?? Theme.textSecondary)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(tint ?? .primary)
                // Explicit colours: inside a Button, `.secondary` takes the lavender tint.
                if let subtitle { Text(subtitle).font(.footnote).foregroundStyle(Theme.textSecondary) }
            }
            if let value {
                Spacer(minLength: 8)
                Text(value).font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

/// Section title: white and bold in sentence case, instead of the grey small-caps system header.
private struct SectionHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.title3.bold())
            // Explicit white: a list header turns `.primary` into the grey header colour.
            .foregroundStyle(Color.white)
            .textCase(nil)
            .padding(.leading, -4)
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
