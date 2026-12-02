import SwiftData
import SwiftUI

private func lookup(_ all: [Track], _ ids: [String]) -> [Track] {
    let byID = Dictionary(all.map { ($0.videoID, $0) }, uniquingKeysWith: { a, _ in a })
    return ids.compactMap { byID[$0] }
}

struct CollectionView: View {
    let collection: TTCollection
    @Environment(LibraryManager.self) private var library
    @Query private var allTracks: [Track]
    @State private var syncing = false
    @State private var editing = false

    var body: some View {
        TrackList(
            title: collection.title,
            subtitle: collection.owner.isEmpty ? "Collection TikTok" : "Collection de @\(collection.owner)",
            tracks: lookup(allTracks, collection.trackIDs),
            cover: collection.coverURL,
            sortKey: "sort.collection",
            playContext: ListRoute.collection(collection.sourceURL).contextKey,
            onEdit: { editing = true }
        )
        .sheet(isPresented: $editing) {
            EditListView(kind: "collection", initialTitle: collection.title, coverURL: collection.coverURL,
                         tracks: lookup(allTracks, collection.trackIDs)) { title, cover, ids in
                library.applyEdits(to: collection, title: title, cover: cover, orderedIDs: ids)
            }
            .hapticButtonStyle(.automatic)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { editing = true } label: { Label("Modifier (titre, pochette, ordre)", systemImage: "pencil") }
                    if !collection.hiddenIDs.isEmpty {
                        Button {
                            Task { syncing = true; await library.restoreHidden(in: collection); syncing = false }
                        } label: { Label("Remettre les sons retirés (\(collection.hiddenIDs.count))", systemImage: "arrow.uturn.backward") }
                    }
                    Button {
                        Task { syncing = true; await library.sync(collection); syncing = false }
                    } label: { Label("Synchroniser avec TikTok", systemImage: "arrow.triangle.2.circlepath") }
                    Button { library.retryAllFailed() } label: { Label("Réessayer les échecs", systemImage: "arrow.clockwise") }
                    if let url = URL(string: collection.sourceURL) {
                        Link(destination: url) { Label("Ouvrir dans TikTok", systemImage: "arrow.up.right.square") }
                    }
                    if let last = collection.lastSync {
                        Text("Synchronisée \(last.formatted(.relative(presentation: .named)))")
                    }
                } label: {
                    if syncing { ProgressView() } else { Image(systemName: "ellipsis") }
                }
            }
        }
        .refreshable { await library.sync(collection) }
    }
}

struct AllTracksView: View {
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]

    var body: some View {
        TrackList(title: "Tous les sons", subtitle: "Toute ta bibliothèque", tracks: tracks, symbol: "music.note.list", sortKey: "sort.all", playContext: ListRoute.all.contextKey)
    }
}

struct FavoritesView: View {
    @Query(filter: #Predicate<Track> { $0.isFavorite }, sort: \Track.favoritedAt, order: .reverse) private var tracks: [Track]

    var body: some View {
        TrackList(title: "Titres likés", subtitle: "Tes coups de cœur", tracks: tracks, symbol: "heart.fill",
                  symbolColors: [Color(red: 1.0, green: 0.3, blue: 0.75), Theme.accent], sortKey: "sort.fav", playContext: ListRoute.favorites.contextKey)
    }
}

struct RecentlyPlayedView: View {
    @Query(filter: #Predicate<Track> { $0.lastPlayedAt != nil }, sort: \Track.lastPlayedAt, order: .reverse) private var tracks: [Track]

    var body: some View {
        TrackList(title: "Écoutés récemment", subtitle: nil, tracks: Array(tracks.prefix(50)), symbol: "clock.arrow.circlepath",
                  symbolColors: [Color(red: 0.2, green: 0.55, blue: 1.0), Theme.accent], sortKey: "sort.recent", playContext: ListRoute.recent.contextKey)
    }
}

struct PlaylistView: View {
    let playlist: Playlist
    @Environment(LibraryManager.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Query private var allTracks: [Track]
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        TrackList(
            title: playlist.name,
            subtitle: "Playlist",
            tracks: lookup(allTracks, playlist.trackIDs),
            cover: playlist.coverURL,
            sortKey: "sort.playlist",
            playContext: ListRoute.playlist(playlist.createdAt.timeIntervalSinceReferenceDate).contextKey,
            removeLabel: "Retirer de la playlist",
            onRemove: { t in library.remove(ids: [t.videoID], from: playlist) },
            onMove: { from, to in library.move(in: playlist, from: from, to: to) },
            onEdit: { editing = true }
        )
        .sheet(isPresented: $editing) {
            EditListView(kind: "playlist", initialTitle: playlist.name, coverURL: playlist.coverURL,
                         tracks: lookup(allTracks, playlist.trackIDs)) { title, cover, ids in
                library.applyEdits(to: playlist, title: title, cover: cover, orderedIDs: ids)
            }
            .hapticButtonStyle(.automatic)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { editing = true } label: { Label("Modifier (titre, pochette, ordre)", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Supprimer la playlist", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis") }
            }
        }
        .confirmationDialog("Supprimer la playlist « \(playlist.name) » ? Les sons restent dans ta bibliothèque.", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { dismiss(); library.delete(playlist) }
        }
    }
}

/// Shared list: big cover, title, Play / Shuffle, sort, tracks.
struct TrackList: View {
    let title: String
    let subtitle: String?
    let tracks: [Track]
    var symbol: String? = nil
    var symbolColors: [Color] = [Theme.secondary, Theme.accent]
    var sortKey: String
    /// Identifies this list for the player (remembers shuffle / repeat per list).
    var playContext: String?
    var removeLabel: String? = nil
    var onRemove: ((Track) -> Void)? = nil
    var onMove: ((IndexSet, Int) -> Void)? = nil
    var cover: URL? = nil
    var onEdit: (() -> Void)? = nil

    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @State private var query = ""
    @AppStorage private var sortRaw: String

    init(title: String, subtitle: String?, tracks: [Track], cover: URL? = nil, symbol: String? = nil, symbolColors: [Color] = [Theme.secondary, Theme.accent],
         sortKey: String, playContext: String? = nil, removeLabel: String? = nil, onRemove: ((Track) -> Void)? = nil, onMove: ((IndexSet, Int) -> Void)? = nil,
         onEdit: (() -> Void)? = nil) {
        self.cover = cover
        self.onEdit = onEdit
        self.title = title
        self.subtitle = subtitle
        self.tracks = tracks
        self.symbol = symbol
        self.symbolColors = symbolColors
        self.sortKey = sortKey
        self.playContext = playContext
        self.removeLabel = removeLabel
        self.onRemove = onRemove
        self.onMove = onMove
        _sortRaw = AppStorage(wrappedValue: TrackSort.original.rawValue, sortKey)
    }

    private var sort: TrackSort { TrackSort(rawValue: sortRaw) ?? .original }

    private var shown: [Track] {
        let sorted = sort.apply(tracks)
        guard !query.isEmpty else { return sorted }
        return sorted.filter {
            $0.displayTitle.localizedCaseInsensitiveContains(query) || $0.artist.localizedCaseInsensitiveContains(query) || $0.uploader.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        let list = shown
        let playable = list.compactMap(\.playable)
        let totalDuration = playable.reduce(0) { $0 + $1.duration }
        List {
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if let symbol { SymbolCover(symbol: symbol, size: 180, colors: symbolColors) }
                        else { ListCover(cover: cover, urls: tracks.map(\.artworkURL), size: 180) }
                    }
                    .shadow(color: .black.opacity(0.55), radius: 24, y: 14)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 20)

                    Text(title).font(.title.bold()).lineLimit(2)
                    Text([subtitle, "\(sonsLabel(playable.count))", totalDuration > 0 ? durationText(totalDuration) : nil].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .padding(.top, 4)

                    HStack(spacing: 4) {
                        if let onEdit {
                            Button(action: onEdit) {
                                Image(systemName: "pencil").font(.title3).frame(width: 44, height: 44)
                            }
                            .foregroundStyle(Theme.textSecondary)
                            .accessibilityLabel("Modifier")
                        }
                        Spacer()
                        Button { player.play(playable, shuffled: true, context: playContext) } label: {
                            Image(systemName: "shuffle").font(.title2.weight(.semibold)).frame(width: 48, height: 48)
                        }
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Lecture aléatoire")
                        Button { player.play(playable, shuffled: false, context: playContext) } label: {
                            Image(systemName: "play.fill").font(.title2.weight(.bold))
                                .foregroundStyle(Theme.accentInk)
                                .offset(x: 2)
                                .frame(width: 56, height: 56)
                                .background(Theme.accent, in: .circle)
                        }
                        .accessibilityLabel("Lecture")
                    }
                    .hapticButtonStyle(.plain)
                    .buttonHaptic(.medium)
                    .disabled(playable.isEmpty)
                    .opacity(playable.isEmpty ? 0.4 : 1)
                    .padding(.top, 10)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            Section {
                if list.isEmpty {
                    Text(query.isEmpty ? "Spooky n'a encore rien rangé ici 👻" : "Aucun résultat.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 30)
                        .listRowBackground(Color.clear)
                }
                ForEach(list) { track in
                    TrackRow(track: track, isCurrent: player.current?.id == track.videoID) { library.retry(track) }
                        .onTapGesture {
                                Haptics.play(.light)
                            guard let p = track.playable, let i = playable.firstIndex(of: p) else {
                                if track.status == .failed { library.retry(track) }
                                return
                            }
                            player.play(playable, startAt: i, context: playContext)
                        }
                        .trackActions(track, removeLabel: removeLabel, onRemove: onRemove.map { f in { f(track) } })
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Color.white.opacity(0.08))
                }
                .onMove(perform: onMove != nil && sort == .original && query.isEmpty ? { onMove?($0, $1) } : nil)
            }
        }
        .listStyle(.plain)
        // Room under the last row so the mini player doesn't cover it.
        .contentMargins(.bottom, player.current != nil ? 84 : 16, for: .scrollContent)
        .sensoryFeedback(.selection, trigger: sortRaw)
        .searchable(text: $query, prompt: "Rechercher dans la liste")
        .scrollContentBackground(.hidden)
        .background {
            // Header tinted by the cover, fading into the night-violet ground (like Spotify).
            ZStack(alignment: .top) {
                Theme.background
                LinearGradient(colors: [headerTint, headerTint.opacity(0.45), Theme.background], startPoint: .top, endPoint: .bottom)
                    .frame(height: 440)
            }
            .ignoresSafeArea()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Trier par", selection: $sortRaw) {
                        ForEach(TrackSort.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                } label: { Image(systemName: "arrow.up.arrow.down") }
            }
            if onMove != nil && sort == .original {
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
            }
        }
    }

    private var headerTint: Color {
        if symbol != nil { return Theme.night }
        if let url = cover ?? tracks.lazy.compactMap(\.artworkURL).first { return ArtworkColor.color(for: url) }
        return Theme.night
    }

    private func durationText(_ s: Double) -> String {
        let m = Int(s / 60)
        return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min"
    }
}

// MARK: - Routing to a list (used by the player's "open the list being played")

/// A library list the player can come from. Its `contextKey` is what the player stores.
enum ListRoute: Hashable {
    case collection(String)   // TTCollection.sourceURL
    case playlist(Double)     // Playlist.createdAt.timeIntervalSinceReferenceDate
    case favorites, all, recent

    var contextKey: String {
        switch self {
        case .collection(let url): "collection:\(url)"
        case .playlist(let t): "playlist:\(t)"
        case .favorites: "favorites"
        case .all: "all"
        case .recent: "recent"
        }
    }

    init?(contextKey: String?) {
        guard let key = contextKey else { return nil }
        switch key {
        case "favorites": self = .favorites
        case "all": self = .all
        case "recent": self = .recent
        default:
            if key.hasPrefix("collection:") { self = .collection(String(key.dropFirst("collection:".count))) }
            else if key.hasPrefix("playlist:"), let t = Double(key.dropFirst("playlist:".count)) { self = .playlist(t) }
            else { return nil }
        }
    }
}

/// Shows the page of a `ListRoute`.
struct ListRouteView: View {
    let route: ListRoute
    @Query private var collections: [TTCollection]
    @Query private var playlists: [Playlist]

    var body: some View {
        switch route {
        case .favorites: FavoritesView()
        case .all: AllTracksView()
        case .recent: RecentlyPlayedView()
        case .collection(let url):
            if let c = collections.first(where: { $0.sourceURL == url }) { CollectionView(collection: c) }
            else { ContentUnavailableView("Collection introuvable", systemImage: "questionmark.folder").themedBackground() }
        case .playlist(let t):
            if let p = playlists.first(where: { $0.createdAt.timeIntervalSinceReferenceDate == t }) { PlaylistView(playlist: p) }
            else { ContentUnavailableView("Playlist introuvable", systemImage: "questionmark.folder").themedBackground() }
        }
    }
}

/// Lets the player ask the current tab to open a list page.
@MainActor
@Observable
final class Router {
    /// Set by the player, consumed by RootView (which pushes it on the current tab).
    var request: ListRoute?
}
