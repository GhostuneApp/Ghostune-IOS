import SwiftData
import SwiftUI

struct SearchView: View {
    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @Query(sort: \TTCollection.createdAt, order: .reverse) private var collections: [TTCollection]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]
    @State private var query = ""

    private var matches: [Track] {
        guard !query.isEmpty else { return [] }
        return tracks.filter {
            $0.displayTitle.localizedCaseInsensitiveContains(query) || $0.artist.localizedCaseInsensitiveContains(query)
                || $0.uploader.localizedCaseInsensitiveContains(query) || $0.title.localizedCaseInsensitiveContains(query)
        }
    }

    /// Most frequent artists, to browse when the search field is empty.
    private var topArtists: [(name: String, count: Int, art: URL?)] {
        let groups = Dictionary(grouping: tracks.filter { $0.status == .done && !$0.artist.isEmpty }, by: \.artist)
        return groups.map { ($0.key, $0.value.count, $0.value.first?.artworkURL) }
            .sorted { $0.1 > $1.1 }.prefix(12).map { $0 }
    }

    var body: some View {
        // Rows get a clear background per section: plain list rows default to pure black.
        List {
            if query.isEmpty {
                Section("Artistes") {
                    ForEach(topArtists, id: \.name) { a in
                        Button { query = a.name } label: {
                            HStack(spacing: 12) {
                                ArtworkView(url: a.art, size: 44, corner: 22)
                                VStack(alignment: .leading) {
                                    Text(a.name).foregroundStyle(.primary)
                                    Text("\(sonsLabel(a.count))").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Color.clear)
            } else {
                let cols = collections.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.owner.localizedCaseInsensitiveContains(query) }
                let pls = playlists.filter { $0.name.localizedCaseInsensitiveContains(query) }
                if !cols.isEmpty || !pls.isEmpty {
                    Section("Listes") {
                        ForEach(cols) { c in NavigationLink(c.title) { CollectionView(collection: c) } }
                        ForEach(pls) { p in NavigationLink(p.name) { PlaylistView(playlist: p) } }
                    }
                    .listRowBackground(Color.clear)
                }
                Section("Sons") {
                    let playable = matches.compactMap(\.playable)
                    if matches.isEmpty { Text("Aucun résultat").foregroundStyle(.secondary) }
                    ForEach(matches) { t in
                        TrackRow(track: t, isCurrent: player.current?.id == t.videoID) { library.retry(t) }
                            .onTapGesture {
                                Haptics.play(.light)
                                if let p = t.playable, let i = playable.firstIndex(of: p) { player.play(playable, startAt: i) }
                            }
                            .trackActions(t)
                    }
                }
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .themedBackground()
        .navigationTitle("Recherche")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre, artiste, @créateur…")
    }
}
