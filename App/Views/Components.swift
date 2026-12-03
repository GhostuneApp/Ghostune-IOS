import CoreImage
import SwiftData
import SwiftUI

/// Keeps artworks in memory, already decoded, so views don't re-read and re-decode the file on every refresh.
///
/// Small artworks (list rows, carousels) are cached as thumbnails at the size they're shown, decoded off the
/// main thread: scrolling never waits for a JPEG decode, and a 48 pt row doesn't hold a 600 px image.
@MainActor
enum ImageCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 80 * 1024 * 1024
        return c
    }()

    /// Bumped by `invalidate` so every cached size of a replaced file is ignored.
    private static var versions: [String: Int] = [:]

    /// Max pixel side for an image shown at `points`; nil = full size. A few buckets keep the cache small.
    static func pixelBucket(forPoints points: CGFloat, scale: CGFloat) -> Int? {
        let px = points * scale
        if px <= 150 { return 150 }
        if px <= 300 { return 300 }
        if px <= 480 { return 480 }
        return nil
    }

    private static func key(_ url: URL, _ maxPixel: Int?) -> NSString {
        "\(url.path)|\(versions[url.path] ?? 0)|\(maxPixel ?? 0)" as NSString
    }

    /// Cached image only (no disk access): used by views during render.
    static func cached(_ url: URL, maxPixel: Int? = nil) -> UIImage? {
        cache.object(forKey: key(url, maxPixel))
    }

    /// Synchronous load (full size, decoded). For the few places that need the image right away
    /// (player background, lock screen, color extraction).
    static func image(_ url: URL) -> UIImage? {
        if let hit = cached(url) { return hit }
        guard let image = decode(url, maxPixel: nil) else { return nil }
        store(image, url: url, maxPixel: nil)
        return image
    }

    /// Loads and decodes off the main thread, then caches.
    static func load(_ url: URL, maxPixel: Int?) async -> UIImage? {
        if let hit = cached(url, maxPixel: maxPixel) { return hit }
        let image = await Task.detached(priority: .userInitiated) { decode(url, maxPixel: maxPixel) }.value
        if let image { store(image, url: url, maxPixel: maxPixel) }
        return image
    }

    /// A small, already-blurred version of the artwork for full-screen backgrounds. Blurring a 64 px image
    /// once is far cheaper than a live `.blur(radius: 60)` on a full-screen image, which the GPU redoes on
    /// every frame of an animation (swipes, opening / closing the player).
    static func blurred(_ url: URL) -> UIImage? {
        let k = key(url, -1)
        if let hit = cache.object(forKey: k) { return hit }
        guard let small = decode(url, maxPixel: 64), let cg = small.cgImage else { return nil }
        let input = CIImage(cgImage: cg)
        // 60 pt over a phone-high background ≈ 4.5 px at this size.
        guard let filter = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputImageKey: input.clampedToExtent(),
                                                                         kCIInputRadiusKey: 4.5]),
              let output = filter.outputImage?.cropped(to: input.extent),
              let blurredCG = blurContext.createCGImage(output, from: input.extent)
        else { return nil }
        let image = UIImage(cgImage: blurredCG)
        cache.setObject(image, forKey: k, cost: blurredCG.width * blurredCG.height * 4)
        return image
    }

    private static let blurContext = CIContext(options: [.cacheIntermediates: false])

    static func invalidate(_ url: URL) { versions[url.path, default: 0] += 1 }

    private static func store(_ image: UIImage, url: URL, maxPixel: Int?) {
        let px = image.size.width * image.size.height * image.scale * image.scale
        cache.setObject(image, forKey: key(url, maxPixel), cost: Int(px * 4))
    }

    /// Reads the file and decodes it now (not lazily at draw time), downscaled to `maxPixel` if given.
    nonisolated private static func decode(_ url: URL, maxPixel: Int?) -> UIImage? {
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        guard let maxPixel else { return image.preparingForDisplay() ?? image }
        let w = image.size.width * image.scale, h = image.size.height * image.scale
        let ratio = CGFloat(maxPixel) / max(min(w, h), 1)   // fill: the shorter side reaches maxPixel
        guard ratio < 1 else { return image.preparingForDisplay() ?? image }
        return image.preparingThumbnail(of: CGSize(width: (w * ratio).rounded(), height: (h * ratio).rounded())) ?? image
    }
}

/// Main color of an artwork, darkened enough for white text on top (Spotify-like backgrounds).
@MainActor
enum ArtworkColor {
    private static var cache: [String: Color] = [:]

    static func color(for url: URL) -> Color {
        if let c = cache[url.path] { return c }
        let c = compute(url) ?? Color(white: 0.16)
        if cache.count > 400 { cache.removeAll() }
        cache[url.path] = c
        return c
    }

    private static func compute(_ url: URL) -> Color? {
        guard let cg = ImageCache.image(url)?.cgImage else { return nil }
        let side = 16
        var px = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &px, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        // Average weighted toward colorful, mid-bright pixels (skips black borders and white glare).
        var r = 0.0, g = 0.0, b = 0.0, total = 0.0
        for i in stride(from: 0, to: px.count, by: 4) {
            let pr = Double(px[i]) / 255, pg = Double(px[i + 1]) / 255, pb = Double(px[i + 2]) / 255
            let mx = max(pr, pg, pb), mn = min(pr, pg, pb)
            let sat = mx > 0 ? (mx - mn) / mx : 0
            let w = 0.05 + sat * sat * (mx > 0.12 && mx < 0.97 ? 1 : 0.2)
            r += pr * w; g += pg * w; b += pb * w; total += w
        }
        guard total > 0 else { return nil }
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
        UIColor(red: r / total, green: g / total, blue: b / total, alpha: 1).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        // Rich but dark: readable white text, never a washed-out grey (unless the artwork is grey).
        // Grey / black & white artworks: a soft charcoal rather than a flat mid grey.
        if s < 0.12 { return Color(hue: h, saturation: s, brightness: min(max(v, 0.24), 0.3)) }
        let sat = min(max(s * 1.25, 0.45), 0.85)
        return Color(hue: h, saturation: sat, brightness: min(max(v, 0.42), 0.52))
    }
}

struct ArtworkView: View {
    let url: URL?
    var size: CGFloat = 48
    var corner: CGFloat = 6

    @Environment(\.displayScale) private var displayScale
    /// Set once the off-main-thread load finishes (cache misses only).
    @State private var loaded: UIImage?
    @State private var loadedKey: String?

    private var maxPixel: Int? { ImageCache.pixelBucket(forPoints: size, scale: displayScale) }
    private var loadKey: String? { url.map { "\($0.path)|\(maxPixel ?? 0)" } }

    var body: some View {
        Group {
            if let image = current {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.gradient.opacity(0.35)
                    LucideIcon("music", size: size * 0.4)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .task(id: loadKey) {
            guard let url, ImageCache.cached(url, maxPixel: maxPixel) == nil else { return }
            let image = await ImageCache.load(url, maxPixel: maxPixel)
            loaded = image
            loadedKey = loadKey
        }
    }

    /// Cache hit (instant, no disk access), or the image this view just loaded.
    private var current: UIImage? {
        guard let url else { return nil }
        if let hit = ImageCache.cached(url, maxPixel: maxPixel) { return hit }
        return loadedKey == loadKey ? loaded : nil
    }
}

/// 2×2 mosaic of the first artworks, used as a collection / playlist cover.
struct CollectionCover: View {
    let urls: [URL?]
    var size: CGFloat = 56
    var corner: CGFloat? = nil

    var body: some View {
        let picks = Array(urls.compactMap { $0 }.prefix(4))
        Group {
            if picks.count >= 4 {
                let half = size / 2
                VStack(spacing: 0) {
                    HStack(spacing: 0) { ArtworkView(url: picks[0], size: half, corner: 0); ArtworkView(url: picks[1], size: half, corner: 0) }
                    HStack(spacing: 0) { ArtworkView(url: picks[2], size: half, corner: 0); ArtworkView(url: picks[3], size: half, corner: 0) }
                }
            } else {
                ArtworkView(url: picks.first, size: size, corner: 0)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner ?? min(size * 0.05, 8), style: .continuous))
    }
}

/// A collection / playlist cover: the custom image if any, otherwise a mosaic of the artworks.
struct ListCover: View {
    let cover: URL?
    let urls: [URL?]
    var size: CGFloat = 56
    /// nil = the standard rounding for this size.
    var corner: CGFloat? = nil

    var body: some View {
        // No disk check here (it ran on every render): `coverFileName` is cleared whenever the file is removed.
        if let cover {
            ArtworkView(url: cover, size: size, corner: corner ?? min(size * 0.05, 8))
        } else {
            CollectionCover(urls: urls, size: size, corner: corner)
        }
    }
}

/// Gradient square with an SF Symbol (Favoris, Tous les sons…).
struct SymbolCover: View {
    let symbol: String
    var size: CGFloat = 56
    var colors: [Color] = [Theme.secondary, Theme.accent]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            LucideIcon(symbol, size: size * 0.4)
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

/// Flat square with an SF Symbol, flush in a tile (Titres likés, Mix aléatoire…).
struct FlatSymbolCover: View {
    let symbol: String
    var size: CGFloat = 56
    var background: Color = Theme.row
    var foreground: Color = Theme.accent

    var body: some View {
        LucideIcon(symbol, size: size * 0.38)
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(background)
    }
}

func sonsLabel(_ n: Int) -> String { n <= 1 ? "\(n) son" : "\(n) sons" }

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let s = Int(seconds.rounded())
    return String(format: "%d:%02d", s / 60, s % 60)
}

struct TrackRow: View {
    let track: Track
    let isCurrent: Bool
    var onRetry: () -> Void = {}

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: track.artworkURL, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.displayTitle)
                    .font(.body.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Theme.accent : .primary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if track.isFavorite {
                        LucideIcon("heart-fill", size: 12).foregroundStyle(Theme.accent)
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(track.status == .failed ? Color(red: 1.0, green: 0.48, blue: 0.52) : Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            switch track.status {
            case .done:
                if isCurrent { LucideIcon("audio-lines").foregroundStyle(Theme.accent).nowPlayingPulse() }
                else { Text(formatTime(track.duration)).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            case .downloading:
                ProgressView().controlSize(.small)
            case .pending:
                LucideIcon("circle-arrow-down").foregroundStyle(.secondary)
            case .failed:
                Button(action: onRetry) { LucideIcon("rotate-cw", size: 20) }
                    .hapticButtonStyle(.plain).foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.52))
                    .accessibilityLabel("Réessayer")
            }
        }
        .opacity(track.status == .done ? 1 : 0.6)
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        switch track.status {
        case .failed: return track.errorMessage ?? "Échec du téléchargement"
        case .pending: return "En attente…"
        case .downloading: return "Téléchargement…"
        case .done:
            if track.uploader.isEmpty || track.uploader == track.artist { return track.artist }
            return "\(track.artist) · @\(track.uploader)"
        }
    }
}

// MARK: - Track actions (context menu + swipe)

/// Long-press menu and swipe actions shared by every track list.
struct TrackActions: ViewModifier {
    let track: Track
    var removeLabel: String?
    var onRemove: (() -> Void)?

    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @State private var renaming = false
    @State private var newName = ""
    @State private var pickingPlaylist = false
    @State private var confirmDelete = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                if let p = track.playable {
                    Button { player.playNext(p) } label: { Label("Lire ensuite", lucide: "list-start") }
                    Button { player.addToQueue(p) } label: { Label("Ajouter à la file d'attente", lucide: "list-end") }
                }
                Button { pickingPlaylist = true } label: { Label("Ajouter à une playlist…", lucide: "list-music") }
                Button { library.toggleFavorite(track) } label: {
                    Label(track.isFavorite ? "Retirer des favoris" : "J'aime", lucide: track.isFavorite ? "heart-off" : "heart")
                }
                Divider()
                Button { newName = track.displayTitle; renaming = true } label: { Label("Renommer", lucide: "pencil") }
                if track.status == .done {
                    Button { library.redownload(track) } label: { Label("Retélécharger le son", lucide: "circle-arrow-down") }
                }
                if let url = URL(string: track.sourceURL) {
                    Link(destination: url) { Label("Voir sur TikTok", lucide: "square-arrow-out-up-right") }
                }
                if let onRemove, let removeLabel {
                    Button(role: .destructive, action: onRemove) { Label(removeLabel, lucide: "circle-minus") }
                }
                Button(role: .destructive) { confirmDelete = true } label: { Label("Supprimer le son", lucide: "trash-2") }
            }
            .swipeActions(edge: .leading) {
                if let p = track.playable {
                    Button { player.playNext(p) } label: { Label("Lire ensuite", lucide: "list-start") }
                        .tint(.indigo)
                }
                Button { library.toggleFavorite(track) } label: { Label("J'aime", lucide: track.isFavorite ? "heart-off" : "heart-fill") }
                    .tint(Theme.accent)
            }
            .swipeActions(edge: .trailing) {
                if let onRemove {
                    Button(role: .destructive, action: onRemove) { Label(removeLabel ?? "Retirer", lucide: "circle-minus") }
                }
                Button { pickingPlaylist = true } label: { Label("Playlist", lucide: "list-music") }
                    .tint(.blue)
            }
            .alert("Renommer le son", isPresented: $renaming) {
                TextField("Titre", text: $newName)
                Button("Annuler", role: .cancel) {}
                Button("OK") { library.rename(track, to: newName) }
            }
            .confirmationDialog("Supprimer « \(track.displayTitle) » de l'iPhone et de toutes les listes ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    player.forget(ids: [track.videoID])
                    library.deleteTrack(track)
                }
            }
            .sheet(isPresented: $pickingPlaylist) { PlaylistPicker(tracks: [track]).hapticButtonStyle(.automatic) }
    }
}

extension View {
    func trackActions(_ track: Track, removeLabel: String? = nil, onRemove: (() -> Void)? = nil) -> some View {
        modifier(TrackActions(track: track, removeLabel: removeLabel, onRemove: onRemove))
    }
}

/// Sheet to add tracks to an existing or new playlist.
struct PlaylistPicker: View {
    let tracks: [Track]
    @Environment(LibraryManager.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]
    @Query private var allTracks: [Track]
    @State private var newName = ""
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                Button { creating = true } label: {
                    HStack(spacing: 14) {
                        SymbolCover(symbol: "plus", size: 48, colors: [.gray.opacity(0.5), .gray.opacity(0.3)])
                        Text("Nouvelle playlist").font(.headline)
                    }
                }
                .listRowBackground(Theme.row)
                ForEach(playlists) { p in
                    Button {
                        for t in tracks { library.add(t, to: p) }
                        dismiss()
                    } label: {
                        HStack(spacing: 14) {
                            ListCover(cover: p.coverURL, urls: artworks(p), size: 48)
                            VStack(alignment: .leading) {
                                Text(p.name).font(.headline).foregroundStyle(.primary)
                                Text("\(sonsLabel(p.trackIDs.count))").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if tracks.allSatisfy({ p.trackIDs.contains($0.videoID) }) {
                                LucideIcon("check").foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
                .listRowBackground(Theme.row)
            }
            .themedBackground()
            .navigationTitle("Ajouter à une playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
            .alert("Nouvelle playlist", isPresented: $creating) {
                TextField("Nom", text: $newName)
                Button("Annuler", role: .cancel) {}
                Button("Créer") {
                    library.createPlaylist(named: newName, with: tracks.map(\.videoID))
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func artworks(_ p: Playlist) -> [URL?] {
        let byID = Dictionary(allTracks.map { ($0.videoID, $0) }, uniquingKeysWith: { a, _ in a })
        return p.trackIDs.prefix(8).compactMap { byID[$0]?.artworkURL }
    }
}

// MARK: - Icons

/// A Lucide icon (lucide.dev, ISC, see THIRD_PARTY_LICENSES.md) from the asset catalog (`lucide-<name>`).
/// Unlike SF Symbols it doesn't follow `.font`: give it a size (scaled with Dynamic Type). The colour is the
/// foreground style. `<name>-fill` / `<name>-bold` exist for a few icons (heart, play, house…).
struct LucideIcon: View {
    let name: String
    @ScaledMetric private var size: CGFloat

    init(_ name: String, size: CGFloat = 18) {
        self.name = name
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        Image("lucide-\(name)")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

extension Image {
    /// A Lucide icon at its natural 24 pt (menus, labels).
    init(lucide name: String) { self.init("lucide-\(name)") }
}

extension Label where Title == Text, Icon == Image {
    /// `Label(_:systemImage:)` with a Lucide icon.
    init(_ title: some StringProtocol, lucide name: String) {
        self.init { Text(title) } icon: { Image(lucide: name) }
    }
}

extension Label where Title == Text, Icon == LucideIcon {
    /// Label set in running text (not a menu): the icon sized to sit with the text's font.
    init(_ title: some StringProtocol, lucide name: String, size: CGFloat) {
        self.init { Text(title) } icon: { LucideIcon(name, size: size) }
    }
}

extension View {
    /// Small pop when `value` changes (stands in for `.symbolEffect(.bounce)` on icons that aren't SF Symbols).
    func iconBounce(_ value: some Equatable) -> some View {
        keyframeAnimator(initialValue: 1.0, trigger: value) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            SpringKeyframe(1.25, duration: 0.15)
            SpringKeyframe(1.0, duration: 0.35)
        }
    }

    /// Slow breathing for the "now playing" indicator (stands in for `.symbolEffect(.variableColor)`).
    func nowPlayingPulse() -> some View {
        phaseAnimator([1.0, 0.35]) { view, opacity in
            view.opacity(opacity)
        } animation: { _ in .easeInOut(duration: 0.7) }
    }
}
