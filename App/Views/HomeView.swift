import SwiftData
import SwiftUI

// MARK: - Home layout (what is shown, in which order)

enum HomeSection: String, CaseIterable, Identifiable {
    case shortcuts, recent, favorites, collections, playlists, mostPlayed, artists, recentlyAdded
    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcuts: "Raccourcis"
        case .recent: "Écoutés récemment"
        case .favorites: "Tes titres likés"
        case .collections: "Tes collections"
        case .playlists: "Tes playlists"
        case .mostPlayed: "Tes préférés du moment"
        case .artists: "Tes artistes"
        case .recentlyAdded: "Ajoutés récemment"
        }
    }

    var icon: String {
        switch self {
        case .shortcuts: "square.grid.2x2.fill"
        case .recent: "clock.arrow.circlepath"
        case .favorites: "heart.fill"
        case .collections: "link"
        case .playlists: "music.note.list"
        case .mostPlayed: "flame.fill"
        case .artists: "person.2.fill"
        case .recentlyAdded: "sparkles"
        }
    }

    var color: Color {
        switch self {
        case .shortcuts: Theme.accent
        case .recent: .blue
        case .favorites: .pink
        case .collections: .indigo
        case .playlists: .purple
        case .mostPlayed: .orange
        case .artists: .teal
        case .recentlyAdded: .green
        }
    }

    static let defaultHidden: Set<HomeSection> = [.artists]
}

/// Persisted as "id:1,id:0,…" (order + visibility).
struct HomeLayout: Equatable {
    var items: [(section: HomeSection, visible: Bool)]

    static func == (a: HomeLayout, b: HomeLayout) -> Bool { a.encoded == b.encoded }

    init(items: [(section: HomeSection, visible: Bool)]) { self.items = items }

    init(raw: String) {
        var seen = Set<HomeSection>()
        var out: [(HomeSection, Bool)] = []
        for part in raw.split(separator: ",") {
            let kv = part.split(separator: ":")
            guard let s = HomeSection(rawValue: String(kv.first ?? "")), !seen.contains(s) else { continue }
            seen.insert(s)
            out.append((s, kv.count < 2 || kv[1] == "1"))
        }
        // New sections added in future versions show up at the end.
        for s in HomeSection.allCases where !seen.contains(s) {
            out.append((s, !HomeSection.defaultHidden.contains(s)))
        }
        items = out.map { (section: $0.0, visible: $0.1) }
    }

    var encoded: String { items.map { "\($0.section.rawValue):\($0.visible ? 1 : 0)" }.joined(separator: ",") }
    var visible: [HomeSection] { items.filter(\.visible).map(\.section) }
}

/// The chips under the title: everything, or one kind of list.
enum HomeFilter: String, CaseIterable, Identifiable {
    case all, collections, playlists, liked
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "Tout"
        case .collections: "Collections"
        case .playlists: "Playlists"
        case .liked: "Likés"
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @Binding var tab: AppTab
    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @Query(sort: \TTCollection.createdAt, order: .reverse) private var collections: [TTCollection]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @AppStorage("home.layout") private var layoutRaw = ""
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var showCustomize = false
    /// Result of the last pull-to-refresh ("3 nouveaux sons"), shown briefly.
    @State private var refreshMessage: String?
    @State private var filter: HomeFilter = .all

    private var layout: HomeLayout { HomeLayout(raw: layoutRaw) }

    /// Derived from `tracks` once per render (not once per access: the dictionary used to be rebuilt
    /// for every cover of every collection, on every refresh).
    private struct Derived {
        let done: [Track]
        let byID: [String: Track]
        init(_ tracks: [Track]) {
            done = tracks.filter { $0.status == .done }
            byID = Dictionary(tracks.map { ($0.videoID, $0) }, uniquingKeysWith: { a, _ in a })
        }
        func artworks(_ ids: [String]) -> [URL?] { ids.prefix(8).map { byID[$0]?.artworkURL } }
    }

    var body: some View {
        let d = Derived(tracks)
        let done = d.done
        return ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if !done.isEmpty { filterChips }
                }

                if library.isDownloading {
                    DownloadBanner().padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Theme.card, in: .rect(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal)
                }

                if done.isEmpty && !library.isDownloading {
                    EmptyLibrary { showAdd = true }
                } else if filter != .all {
                    filteredContent(d)
                } else {
                    ForEach(layout.visible) { s in
                        sectionView(s, d)
                    }
                    Button { showCustomize = true } label: {
                        Label("Personnaliser l'accueil", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Theme.card, in: .capsule)
                    }
                    .hapticButtonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
            }
            .padding(.bottom)
            .animation(.spring(duration: 0.4), value: layoutRaw)
            .animation(.snappy(duration: 0.25), value: filter)
        }
        // Pull down to look for new sounds in every collection.
        .refreshable { await refresh() }
        .overlay(alignment: .top) {
            if let refreshMessage {
                Text(refreshMessage)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: .capsule)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.4), value: refreshMessage)
        .themedBackground()
        .navigationTitle("Accueil")
        // The page draws its own large title (with Spooky), like Spotify; pushed pages keep the bar.
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) { AddCollectionSheet().hapticButtonStyle(.automatic) }
        .sheet(isPresented: $showSettings) { SettingsView().hapticButtonStyle(.automatic) }
        .sheet(isPresented: $showCustomize) { CustomizeHomeView(layoutRaw: $layoutRaw).hapticButtonStyle(.automatic) }
    }

    // MARK: - Header & filters

    private var header: some View {
        HStack(spacing: 10) {
            // Spooky opens the settings (replaces the gear button).
            Button { showSettings = true } label: {
                Image("Spooky").resizable().frame(width: 34, height: 34).clipShape(.circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .padding(.leading, -5)
            .accessibilityLabel("Réglages")
            Text("Accueil").font(.largeTitle.bold())
            Spacer()
            Button { showAdd = true } label: {
                Image(systemName: "plus").font(.title2.weight(.medium)).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Ajouter une collection")
        }
        .foregroundStyle(.primary)
        .hapticButtonStyle(.plain)
        .padding(.leading)
        .padding(.trailing, 6)
        .padding(.top, 8)
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HomeFilter.allCases) { f in
                    Button {
                        filter = (filter == f && f != .all) ? .all : f
                    } label: {
                        Text(f.title)
                            .font(.subheadline.weight(filter == f ? .semibold : .medium))
                            .foregroundStyle(filter == f ? Theme.accentInk : .primary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 32)
                            .background(filter == f ? Theme.accent : Theme.row, in: .capsule)
                            .contentShape(.capsule)
                    }
                    .accessibilityAddTraits(filter == f ? .isSelected : [])
                }
            }
            .padding(.horizontal)
        }
        .hapticButtonStyle(.plain)
        .sensoryFeedback(.selection, trigger: filter)
    }

    /// What a chip other than "Tout" shows: the lists of that kind, or the liked sounds.
    @ViewBuilder
    private func filteredContent(_ d: Derived) -> some View {
        switch filter {
        case .all:
            EmptyView()
        case .collections:
            listGrid(collections.map { c in
                (AnyHashable(c.persistentModelID), c.coverURL, d.artworks(c.trackIDs), c.title,
                 sonsLabel(c.trackIDs.count), AnyView(CollectionView(collection: c)))
            }, empty: "Aucune collection pour l'instant. Touche + pour en ajouter une.")
        case .playlists:
            listGrid(playlists.map { p in
                (AnyHashable(p.persistentModelID), p.coverURL, d.artworks(p.trackIDs), p.name,
                 sonsLabel(p.trackIDs.count), AnyView(PlaylistView(playlist: p)))
            }, empty: "Aucune playlist. Appuie longuement sur un son pour l'ajouter à une playlist.")
        case .liked:
            let favs = tracks.filter { $0.isFavorite && $0.status == .done }
                .sorted { ($0.favoritedAt ?? .distantPast) > ($1.favoritedAt ?? .distantPast) }
            if favs.isEmpty {
                emptyFilter("Aucun titre liké. Touche ♡ dans le lecteur pour garder un son ici.")
            } else {
                let playable = favs.compactMap(\.playable)
                LazyVStack(spacing: 0) {
                    ForEach(favs) { t in
                        Button {
                            if let p = t.playable, let i = playable.firstIndex(of: p) {
                                player.play(playable, startAt: i, context: ListRoute.favorites.contextKey)
                            }
                        } label: {
                            TrackRow(track: t, isCurrent: player.current?.id == t.videoID)
                                .padding(.horizontal).padding(.vertical, 7)
                        }
                        .hapticButtonStyle(.plain)
                        .buttonHaptic(.medium)
                        .trackActions(t)
                    }
                }
            }
        }
    }

    private func listGrid(_ items: [(id: AnyHashable, cover: URL?, urls: [URL?], title: String, subtitle: String, destination: AnyView)], empty: String) -> some View {
        Group {
            if items.isEmpty {
                emptyFilter(empty)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], alignment: .leading, spacing: 18) {
                    ForEach(items, id: \.id) { item in
                        NavigationLink { item.destination } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                GeometryReader { g in ListCover(cover: item.cover, urls: item.urls, size: g.size.width) }
                                    .aspectRatio(1, contentMode: .fit)
                                Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
                .hapticButtonStyle(.plain)
                .padding(.horizontal)
            }
        }
    }

    private func emptyFilter(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.horizontal, 32).padding(.vertical, 40)
    }

    // MARK: - Sections

    @ViewBuilder
    private func sectionView(_ s: HomeSection, _ d: Derived) -> some View {
        switch s {
        case .shortcuts:
            quickGrid(d)
        case .recent:
            let recent = self.recent
            if !recent.isEmpty { section(s.title, destination: AnyView(RecentlyPlayedView())) { carousel(recent) } }
        case .favorites:
            let favs = tracks.filter { $0.isFavorite && $0.status == .done }
                .sorted { ($0.favoritedAt ?? .distantPast) > ($1.favoritedAt ?? .distantPast) }
            if !favs.isEmpty { section(s.title, destination: AnyView(FavoritesView())) { carousel(Array(favs.prefix(15))) } }
        case .collections:
            if !collections.isEmpty {
                section(s.title) {
                    cardsRow(collections.map { c in
                        (AnyHashable(c.persistentModelID), c.coverURL, d.artworks(c.trackIDs), c.title,
                         sonsLabel(c.trackIDs.count), AnyView(CollectionView(collection: c)))
                    })
                }
            }
        case .playlists:
            if !playlists.isEmpty {
                section(s.title) {
                    cardsRow(playlists.map { p in
                        (AnyHashable(p.persistentModelID), p.coverURL, d.artworks(p.trackIDs), p.name,
                         sonsLabel(p.trackIDs.count), AnyView(PlaylistView(playlist: p)))
                    })
                }
            }
        case .mostPlayed:
            let mostPlayed = self.mostPlayed
            if !mostPlayed.isEmpty { section(s.title) { carousel(mostPlayed) } }
        case .artists:
            let artists = self.artists(d.done)
            if !artists.isEmpty { section(s.title) { artistsRow(artists) } }
        case .recentlyAdded:
            if !d.done.isEmpty { section(s.title, destination: AnyView(AllTracksView())) { carousel(Array(d.done.prefix(15))) } }
        }
    }

    private func refresh() async {
        guard !collections.isEmpty else { return }
        let found = await library.refreshAll()
        Haptics.play(found > 0 ? .success : .light)
        refreshMessage = found == 0 ? "Tout est à jour 👻" : "\(found) nouveau\(found > 1 ? "x" : "") son\(found > 1 ? "s" : "") 🎉"
        // Hide it later without keeping the pull-to-refresh spinner on screen.
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            refreshMessage = nil
        }
    }

    // MARK: - Data

    private var recent: [Track] {
        tracks.filter { $0.lastPlayedAt != nil && $0.status == .done }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            .prefix(15).map { $0 }
    }

    private var mostPlayed: [Track] {
        tracks.filter { $0.playCount >= 2 && $0.status == .done }.sorted { $0.playCount > $1.playCount }.prefix(15).map { $0 }
    }

    private func artists(_ done: [Track]) -> [(name: String, tracks: [Track])] {
        let groups = Dictionary(grouping: done.filter { !$0.artist.isEmpty }, by: \.artist)
        return groups.map { ($0.key, $0.value) }.sorted { $0.1.count > $1.1.count }.prefix(15).map { (name: $0.0, tracks: $0.1) }
    }

    // MARK: - Pieces

    private func quickGrid(_ d: Derived) -> some View {
        let done = d.done
        let favCount = tracks.filter(\.isFavorite).count
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            NavigationLink { FavoritesView() } label: {
                quickTile(cover: AnyView(FlatSymbolCover(symbol: "heart.fill", size: 56, background: Theme.accent, foreground: Theme.accentInk)),
                          title: "Titres likés", subtitle: sonsLabel(favCount), playing: player.isPlaying && player.contextKey == ListRoute.favorites.contextKey)
            }
            Button {
                player.play(done.compactMap(\.playable), shuffled: true)
            } label: {
                quickTile(cover: AnyView(FlatSymbolCover(symbol: "shuffle", size: 56)), title: "Mix aléatoire", subtitle: "Toute ta biblio")
            }
            .buttonHaptic(.medium)
            NavigationLink { AllTracksView() } label: {
                quickTile(cover: AnyView(FlatSymbolCover(symbol: "music.note.list", size: 56)),
                          title: "Tous les sons", subtitle: sonsLabel(done.count), playing: player.isPlaying && player.contextKey == ListRoute.all.contextKey)
            }
            ForEach(collections.prefix(3)) { c in
                NavigationLink { CollectionView(collection: c) } label: {
                    quickTile(cover: AnyView(ListCover(cover: c.coverURL, urls: d.artworks(c.trackIDs), size: 56, corner: 0)),
                              title: c.title, subtitle: "Collection",
                              playing: player.isPlaying && player.contextKey == ListRoute.collection(c.sourceURL).contextKey)
                }
            }
        }
        .hapticButtonStyle(.plain)
        .padding(.horizontal)
    }

    /// Spotify-style shortcut: cover flush on the left, title, and the playing bars when this list is playing.
    private func quickTile(cover: AnyView, title: String, subtitle: String, playing: Bool = false) -> some View {
        HStack(spacing: 10) {
            cover
            Text(title).font(.footnote.weight(.semibold)).lineLimit(2)
                .foregroundStyle(playing ? Theme.accent : .primary)
            Spacer(minLength: 0)
            if playing {
                Image(systemName: "waveform").font(.caption.bold()).foregroundStyle(Theme.accent)
                    .symbolEffect(.variableColor.iterative)
                    .padding(.trailing, 10)
            }
        }
        .frame(height: 56)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 8, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint(subtitle)
    }

    private func section<C: View>(_ title: String, destination: AnyView? = nil, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.title2.bold())
                Spacer()
                if let destination {
                    NavigationLink { destination } label: { Text("Tout voir").font(.subheadline.weight(.medium)).foregroundStyle(Theme.textSecondary) }
                }
            }
            .padding(.horizontal)
            content()
        }
    }

    private func carousel(_ items: [Track]) -> some View {
        let playable = items.compactMap(\.playable)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(items) { t in
                    Button {
                        if let p = t.playable, let i = playable.firstIndex(of: p) { player.play(playable, startAt: i) }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            ZStack(alignment: .bottomTrailing) {
                                ArtworkView(url: t.artworkURL, size: 140, corner: 6)
                                if player.current?.id == t.videoID {
                                    Image(systemName: "waveform").font(.caption.bold()).padding(6)
                                        .background(.ultraThinMaterial, in: .circle).padding(6)
                                        .symbolEffect(.variableColor.iterative)
                                }
                            }
                            Text(t.displayTitle).font(.subheadline.weight(.medium)).lineLimit(2)
                                .frame(width: 140, alignment: .leading)
                            Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                .frame(width: 140, alignment: .leading)
                        }
                    }
                    .hapticButtonStyle(.plain)
                    .buttonHaptic(.medium)
                    .trackActions(t)
                }
            }
            .padding(.horizontal)
        }
    }

    private func cardsRow(_ items: [(id: AnyHashable, cover: URL?, urls: [URL?], title: String, subtitle: String, destination: AnyView)]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(items, id: \.id) { item in
                    NavigationLink { item.destination } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            ListCover(cover: item.cover, urls: item.urls, size: 150)
                            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1).frame(width: 150, alignment: .leading)
                            Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
            .padding(.horizontal)
        }
        .hapticButtonStyle(.plain)
    }

    private func artistsRow(_ artists: [(name: String, tracks: [Track])]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(artists, id: \.name) { a in
                    Button {
                        player.play(a.tracks.compactMap(\.playable), shuffled: true)
                    } label: {
                        VStack(spacing: 8) {
                            ArtworkView(url: a.tracks.first?.artworkURL, size: 110, corner: 55)
                            Text(a.name).font(.subheadline.weight(.medium)).lineLimit(1).frame(width: 110)
                            Text(sonsLabel(a.tracks.count)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonHaptic(.medium)
                }
            }
            .padding(.horizontal)
        }
        .hapticButtonStyle(.plain)
    }
}

// MARK: - Customize sheet

struct CustomizeHomeView: View {
    @Binding var layoutRaw: String
    @Environment(\.dismiss) private var dismiss
    @State private var items: [(section: HomeSection, visible: Bool)] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(items.enumerated()), id: \.element.section) { i, item in
                        HStack(spacing: 14) {
                            Image(systemName: item.section.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(item.section.color.gradient, in: .rect(cornerRadius: 8))
                            Text(item.section.title)
                                .foregroundStyle(item.visible ? .primary : .secondary)
                            Spacer()
                            Toggle("", isOn: Binding(get: { items[i].visible }, set: { items[i].visible = $0; save() }))
                                .labelsHidden()
                                .tint(Theme.accent)
                        }
                    }
                    .onMove { from, to in
                        items.move(fromOffsets: from, toOffset: to)
                        Haptics.play(.selection)
                        save()
                    }
                } header: {
                    Text("Sections de l'accueil")
                } footer: {
                    Text("Active ce que tu veux voir et fais glisser ≡ pour changer l'ordre.")
                }
                .listRowBackground(Theme.row)

                Section {
                    Button("Rétablir l'accueil par défaut") {
                        items = HomeLayout(raw: "").items
                        save()
                    }
                }
                .listRowBackground(Theme.row)
            }
            .environment(\.editMode, .constant(.active))
            .sensoryFeedback(.selection, trigger: items.map(\.visible))
            .themedBackground()
            .navigationTitle("Personnaliser l'accueil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
            .onAppear { items = HomeLayout(raw: layoutRaw).items }
        }
    }

    private func save() { layoutRaw = HomeLayout(items: items).encoded }
}
