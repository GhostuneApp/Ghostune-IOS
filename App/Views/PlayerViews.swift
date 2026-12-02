import AVKit
import SwiftData
import SwiftUI

struct MiniPlayer: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(LibraryManager.self) private var library
    let onOpen: () -> Void
    @State private var dragX: CGFloat = 0
    @State private var direction: Edge = .trailing
    /// The library entry of the current sound, looked up once per track change
    /// (not on every render: the view redraws on each frame of a swipe).
    @State private var entry: (id: String, track: Track)?

    var body: some View {
        if let track = player.current {
            let model = entry?.id == track.id ? entry?.track : nil
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    HStack(spacing: 12) {
                        ArtworkView(url: track.artworkURL, size: 42, corner: 6)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .id(track.id)
                    .transition(.asymmetric(insertion: .move(edge: direction).combined(with: .opacity),
                                            removal: .move(edge: direction == .trailing ? .leading : .trailing).combined(with: .opacity)))
                    .offset(x: dragX)
                    .opacity(1 - min(abs(dragX) / 200, 0.7))
                    .clipped()
                    if let t = model {
                        Button { library.toggleFavorite(t) } label: {
                            Image(systemName: t.isFavorite ? "heart.fill" : "heart").font(.title3)
                                .foregroundStyle(t.isFavorite ? Theme.accent : .primary)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: 44, height: 44)
                        }
                        .buttonHaptic(t.isFavorite ? .soft : .success)
                    }
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title2)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 44, height: 44)
                    }
                    .buttonHaptic(.medium)
                }
                .foregroundStyle(.primary)
                .padding(.leading, 8)
                .padding(.trailing, 4)
                .padding(.vertical, 6)

                MiniProgressBar()
                    .frame(height: 2)
                    .padding(.horizontal, 12)
            }
            .padding(.bottom, 4)
            .background {
                // Takes the color of the artwork (falls back to the frosted material).
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.row)
                    .overlay {
                        if let url = track.artworkURL {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(ArtworkColor.color(for: url).opacity(0.92))
                        }
                    }
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                    .animation(.easeInOut(duration: 0.4), value: track.id)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
            .onTapGesture { Haptics.play(.light); onOpen() }
            .gesture(DragGesture(minimumDistance: 20)
                .onChanged { v in
                    if abs(v.translation.width) > abs(v.translation.height) { dragX = v.translation.width }
                }
                .onEnded { v in
                    let dx = v.translation.width
                    if dx < -60 || dx > 60 {
                        direction = dx < 0 ? .trailing : .leading
                        Haptics.play(.rigid)
                        dragX = 0
                        withAnimation(.spring(duration: 0.4, bounce: 0.15)) {
                            if dx < 0 { player.next() } else { player.previousTrack() }
                        }
                    } else {
                        withAnimation(.spring(duration: 0.35, bounce: 0.3)) { dragX = 0 }
                        if v.translation.height < -30 { onOpen() }
                    }
                })
                .onChange(of: track.id, initial: true) { _, id in
                    entry = library.findTrack(id).map { (id, $0) }
                }
        }
    }
}

/// Separate view so only this thin bar redraws when the position ticks, not the whole mini player.
private struct MiniProgressBar: View {
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        let progress = player.duration > 0 ? CGFloat(min(player.currentTime / player.duration, 1)) : 0
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.15))
                Rectangle().fill(.white).frame(width: geo.size.width * progress)
            }
        }
    }
}

/// Thick position bar + times (Spotify-like, easy to grab at the gym). Separate view so the
/// position ticks only redraw this part, not the artwork / video background of the whole player.
private struct PlaybackProgress: View {
    @Environment(AudioPlayer.self) private var player
    @State private var scrubbing: Double?

    var body: some View {
        let duration = max(player.duration, 1)
        let position = scrubbing ?? player.currentTime
        let progress = CGFloat(min(max(position / duration, 0), 1))
        VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule().fill(.white).frame(width: max(geo.size.width * progress, scrubbing == nil ? 6 : 12))
                }
                .frame(height: scrubbing == nil ? 6 : 12)
                .frame(maxHeight: .infinity)
                .animation(.snappy(duration: 0.2), value: scrubbing == nil)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        if scrubbing == nil { Haptics.play(.selection) }
                        scrubbing = Double(min(max(v.location.x / geo.size.width, 0), 1)) * duration
                    }
                    .onEnded { _ in
                        if let s = scrubbing { Haptics.play(.light); player.seek(to: s) }
                        scrubbing = nil
                    })
            }
            .frame(height: 32)
            .accessibilityElement()
            .accessibilityLabel("Position")
            .accessibilityValue("\(formatTime(position)) sur \(formatTime(player.duration))")
            .accessibilityAdjustableAction { dir in
                player.seek(to: min(max(player.currentTime + (dir == .increment ? 5 : -5), 0), player.duration))
            }
            HStack {
                Text(formatTime(position))
                Spacer()
                if player.rate != 1 {
                    Text(speedLabel(player.rate) + (player.pitchFollowsSpeed ? (player.rate < 1 ? " · slowed" : " · sped up") : ""))
                        .foregroundStyle(Theme.accent)
                    Spacer()
                }
                Text("\u{2212}" + formatTime(max(player.duration - position, 0)))
            }
            .font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(.white.opacity(0.7))
        }
    }
}

struct NowPlayingView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(LibraryManager.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router
    @Query private var collections: [TTCollection]
    @Query private var playlists: [Playlist]
    @State private var showQueue = false
    @State private var showEQ = false
    @State private var pickingPlaylist = false
    @AppStorage(LibraryManager.backgroundKey) private var bgMode = "artwork"
    @State private var dragX: CGFloat = 0
    /// Pull-down offset when dragging the artwork / video down to close the player.
    @State private var dragY: CGFloat = 0
    /// Direction locked at the start of a drag (horizontal = change track, vertical = close).
    @State private var dragAxis: Axis?

    private var videoMode: Bool { bgMode == "video" }

    @State private var switching = false
    private let slideDistance: CGFloat = 420

    /// Swipe left = next track, swipe right = previous (like Spotify). Swipe down = close the player.
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                if dragAxis == nil {
                    dragAxis = abs(v.translation.width) > abs(v.translation.height) ? .horizontal : .vertical
                }
                if dragAxis == .vertical {
                    // Follows the finger downwards, rubber-bands upwards.
                    let dy = v.translation.height
                    dragY = dy > 0 ? dy : dy * 0.15
                    return
                }
                guard !switching else { return }
                // Follows the finger, with resistance when there is nothing to go back to.
                let dx = v.translation.width
                let canGoBack = player.index > 0 || player.repeatMode == .all
                dragX = (dx > 0 && !canGoBack) ? dx * 0.25 : dx
            }
            .onEnded { v in
                let axis = dragAxis
                dragAxis = nil
                if axis == .vertical {
                    if v.translation.height > 130 || v.predictedEndTranslation.height > 420 {
                        Haptics.play(.light)
                        dismiss()
                    } else {
                        withAnimation(.spring(duration: 0.4, bounce: 0.25)) { dragY = 0 }
                    }
                    return
                }
                guard !switching else { return }
                let dx = v.translation.width
                let flick = abs(v.predictedEndTranslation.width) > 260
                let canGoBack = player.index > 0 || player.repeatMode == .all
                guard abs(dx) > abs(v.translation.height), abs(dx) > 90 || flick, dx < 0 || canGoBack else {
                    withAnimation(.spring(duration: 0.4, bounce: 0.35)) { dragX = 0 }
                    return
                }
                Haptics.play(.rigid)
                changeTrack(forward: dx < 0)
            }
    }

    /// Slides the current track out, switches, and slides the new one in from the other side.
    private func changeTrack(forward: Bool) {
        guard !switching else { return }
        switching = true
        withAnimation(.easeOut(duration: 0.18)) { dragX = forward ? -slideDistance : slideDistance }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            if forward { player.next() } else { player.previousTrack() }
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { dragX = forward ? slideDistance * 0.7 : -slideDistance * 0.7 }
            withAnimation(.spring(duration: 0.5, bounce: 0.18)) { dragX = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { switching = false }
        }
    }

    /// Tap on the title: closes the player and opens the playlist / collection being played (like Spotify).
    private func openPlayingList() {
        guard let route = ListRoute(contextKey: player.contextKey) else { return }
        Haptics.play(.light)
        dismiss()
        router.request = route
    }

    /// 0 when centered, 1 when fully slid out.
    private var slideProgress: CGFloat { min(abs(dragX) / slideDistance, 1) }
    /// The library entry of the current sound, looked up once per track change (the body redraws on
    /// every frame of a swipe: no database fetch or disk check there).
    @State private var entry: (id: String, track: Track)?
    private var model: Track? { entry?.id == player.current?.id ? entry?.track : nil }

    /// The looping video to show behind the controls, when available.
    /// `videoFileName` is only set once the file is in place, and cleared when videos are deleted.
    private var videoURL: URL? {
        guard videoMode else { return nil }
        return model?.videoURL
    }

    var body: some View {
        ZStack {
            if let track = player.current {
                GeometryReader { geo in
                // Artwork as big as the screen allows, without pushing the controls off small phones.
                let side = min(geo.size.width - 44, max(geo.size.height * 0.4, 200))
                VStack(spacing: 18) {
                    playerHeader(model: model)
                    Spacer(minLength: 0)
                    Group {
                    if videoURL != nil {
                        Color.clear.frame(height: side)
                    } else {
                        ArtworkView(url: track.artworkURL, size: side, corner: 12)
                            .shadow(color: .black.opacity(0.55), radius: 30, y: 18)
                            .scaleEffect(player.isPlaying ? 1 : 0.9)
                            .animation(.spring(duration: 0.45, bounce: 0.3), value: player.isPlaying)
                            .overlay(alignment: .bottom) {
                                if videoMode {
                                    Label("Vidéo en téléchargement…", systemImage: "arrow.down.circle")
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(.ultraThinMaterial, in: .capsule)
                                        .padding(10)
                                }
                            }
                    }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .offset(x: dragX)
                    .scaleEffect(1 - slideProgress * 0.12)
                    .rotation3DEffect(.degrees(Double(dragX / slideDistance) * 18), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .opacity(1 - slideProgress * 0.8)
                    .gesture(swipeGesture)
                    Spacer(minLength: 0)

                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.title).font(.title.bold()).lineLimit(2).minimumScaleFactor(0.85)
                            Text(track.artist).font(.body.weight(.medium)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                        }
                        .offset(x: dragX * 0.55)
                        .opacity(1 - slideProgress)
                        .contentShape(Rectangle())
                        .onTapGesture { openPlayingList() }
                        .gesture(swipeGesture)
                        Spacer(minLength: 0)
                        if let model {
                            Button { library.toggleFavorite(model) } label: {
                                Image(systemName: model.isFavorite ? "heart.fill" : "heart").font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(model.isFavorite ? Theme.accent : .white)
                                    .contentTransition(.symbolEffect(.replace))
                                    .symbolEffect(.bounce, value: model.isFavorite)
                                    .frame(width: 56, height: 56)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(model.isFavorite ? "Retirer des likés" : "J'aime")
                            .buttonHaptic(model.isFavorite ? .soft : .success)
                            .padding(.trailing, -12)
                        }
                    }

                    PlaybackProgress()

                    HStack(spacing: 0) {
                        Button { player.toggleShuffle() } label: {
                            Image(systemName: "shuffle").font(.title3.weight(.semibold))
                                .foregroundStyle(player.shuffle ? Theme.accent : .white.opacity(0.7))
                                .frame(width: 48, height: 56)
                                .overlay(alignment: .bottom) { activeDot(player.shuffle) }
                        }
                        .accessibilityLabel(player.shuffle ? "Aléatoire activé" : "Aléatoire")
                        .buttonHaptic(.selection)
                        Spacer(minLength: 0)
                        Button {
                            if player.currentTime > 3 { player.seek(to: 0) } else { changeTrack(forward: false) }
                        } label: {
                            Image(systemName: "backward.fill").font(.system(size: 34)).frame(width: 64, height: 64).contentShape(Rectangle())
                        }
                        .accessibilityLabel("Précédent")
                        .buttonHaptic(.rigid)
                        Spacer(minLength: 0)
                        Button { player.togglePlay() } label: {
                            // 80 pt: easy to hit mid-set at the gym.
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(Theme.background)
                                .offset(x: player.isPlaying ? 0 : 3)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: 80, height: 80)
                                .background(.white, in: .circle)
                                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                        }
                        .accessibilityLabel(player.isPlaying ? "Pause" : "Lecture")
                        .buttonHaptic(.medium)
                        Spacer(minLength: 0)
                        Button { changeTrack(forward: true) } label: {
                            Image(systemName: "forward.fill").font(.system(size: 34)).frame(width: 64, height: 64).contentShape(Rectangle())
                        }
                        .accessibilityLabel("Suivant")
                        .buttonHaptic(.rigid)
                        Spacer(minLength: 0)
                        Button { player.cycleRepeat() } label: {
                            Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat").font(.title3.weight(.semibold))
                                .foregroundStyle(player.repeatMode == .off ? .white.opacity(0.7) : Theme.accent)
                                .frame(width: 48, height: 56)
                                .overlay(alignment: .bottom) { activeDot(player.repeatMode != .off) }
                        }
                        .accessibilityLabel("Répéter")
                        .buttonHaptic(.selection)
                    }
                    .foregroundStyle(.white)

                    // Bottom bar: video · EQ · speed · queue (AirPlay and the sleep timer live in the ••• menu).
                    HStack(alignment: .top, spacing: 0) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.35)) { bgMode = videoMode ? "artwork" : "video" }
                            if videoMode {
                                library.fetchMissingVideos()
                                library.prioritizeVideo(for: track.id)
                            }
                        } label: {
                            tool(videoMode ? "play.rectangle.fill" : "photo", videoMode ? "Vidéo" : "Pochette", lit: videoMode)
                        }
                        Button { showEQ = true } label: {
                            tool("slider.vertical.3", player.equalizer.enabled ? player.equalizer.presetName : "Égaliseur", lit: player.equalizer.enabled)
                        }
                        speedMenu
                        Button { showQueue = true } label: { tool("list.bullet", "File", lit: false) }
                    }
                    .padding(.bottom, 4)
                }
                .padding(.horizontal, 22)
                .frame(width: geo.size.width, height: geo.size.height)
                }
                .sheet(isPresented: $pickingPlaylist) {
                    if let model { PlaylistPicker(tracks: [model]).hapticButtonStyle(.automatic) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { background }
        .offset(y: dragY)
        // The player is presented in a sheet, which doesn't reliably inherit the app's haptic
        // button style: set it again here so every button (play/pause, next, previous…) vibrates.
        .hapticButtonStyle(.automatic)
        .onChange(of: player.current?.id, initial: true) { _, id in
            entry = id.flatMap { id in library.findTrack(id).map { (id, $0) } }
            if let id, videoMode { library.prioritizeVideo(for: id) }
        }
        .sheet(isPresented: $showQueue) { QueueView().hapticButtonStyle(.automatic) }
        .sheet(isPresented: $showEQ) { EqualizerView().hapticButtonStyle(.automatic) }
    }

    /// Close button, where the music comes from (tap = open that list), and the "more" menu.
    private func playerHeader(model: Track?) -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").font(.title3.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Réduire le lecteur")
            Spacer()
            Button { openPlayingList() } label: {
                VStack(spacing: 1) {
                    Text(contextTitle).font(.footnote.weight(.semibold)).lineLimit(1)
                    if player.queue.count > 1 {
                        Text("\(player.index + 1) sur \(player.queue.count)")
                            .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            .disabled(ListRoute(contextKey: player.contextKey) == nil)
            Spacer()
            Menu {
                Button {
                    // Let the menu close first, then open the system AirPlay picker.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { AirPlayPicker.shared.show() }
                } label: { Label("AirPlay", systemImage: "airplayaudio") }
                sleepMenu
                Divider()
                Button { pickingPlaylist = true } label: { Label("Ajouter à une playlist…", systemImage: "music.note.list") }
                if let model, let url = URL(string: model.sourceURL) {
                    Link(destination: url) { Label("Voir sur TikTok", systemImage: "arrow.up.right.square") }
                }
                if let model, model.status == .done {
                    Button { library.redownload(model) } label: { Label("Retélécharger le son", systemImage: "arrow.down.circle") }
                }
            } label: {
                Image(systemName: "ellipsis").font(.title3.weight(.semibold))
                    .foregroundStyle(sleepActive ? Theme.accent : .white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Plus d'options")
            // Invisible system picker that the "AirPlay" item opens.
            .background { AirPlayPickerHost().frame(width: 1, height: 1).opacity(0.01).allowsHitTesting(false) }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, -10)
        .padding(.top, 8)
    }

    private var contextTitle: String {
        switch ListRoute(contextKey: player.contextKey) {
        case .collection(let url): collections.first { $0.sourceURL == url }?.title ?? "Collection"
        case .playlist(let t): playlists.first { $0.createdAt.timeIntervalSinceReferenceDate == t }?.name ?? "Playlist"
        case .favorites: "Titres likés"
        case .all: "Tous les sons"
        case .recent: "Écoutés récemment"
        case nil: "En lecture"
        }
    }

    /// Small dot under shuffle / repeat when they are on (readable without colour too).
    private func activeDot(_ on: Bool) -> some View {
        Circle().fill(Theme.accent).frame(width: 4, height: 4).opacity(on ? 1 : 0).offset(y: -2)
    }

    /// Icon over a short caption; violet when the option is on.
    private func tool(_ symbol: String, _ caption: String, lit: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.title3).frame(height: 26)
                .contentTransition(.symbolEffect(.replace))
            Text(caption).font(.caption2.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(lit ? Theme.accent : .white.opacity(0.7))
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }

    /// Speed, with the TikTok "slowed" / "sped up" effect (pitch follows the speed).
    private var speedMenu: some View {
        Menu {
            Picker("Vitesse", selection: Binding(get: { player.rate }, set: { Haptics.play(.selection); player.setRate($0) })) {
                ForEach([Float(0.75), 0.85, 0.9, 1, 1.1, 1.2, 1.3, 1.5], id: \.self) { r in
                    Text(r == 1 ? "Normale" : speedLabel(r)).tag(r)
                }
            }
            Toggle(isOn: Binding(get: { player.pitchFollowsSpeed }, set: { player.setPitchFollowsSpeed($0) })) {
                Label("Effet slowed / sped up", systemImage: "waveform.path")
            }
        } label: {
            tool("gauge.with.dots.needle.67percent", player.rate == 1 ? "Vitesse" : speedLabel(player.rate), lit: player.rate != 1)
        }
    }

    private var sleepMenu: some View {
        Menu {
            if player.sleepAt != nil || player.sleepAtTrackEnd {
                Button(role: .destructive) { player.setSleepTimer(minutes: nil) } label: { Label("Désactiver le minuteur", systemImage: "xmark") }
            }
            ForEach([5, 15, 30, 45, 60, 90], id: \.self) { m in
                Button("\(m) minutes") { player.setSleepTimer(minutes: m) }
            }
            Button("Fin du titre") { player.setSleepAtTrackEnd() }
        } label: {
            Label(player.sleepRemaining.map { "Minuteur · \(formatTime($0))" } ?? (player.sleepAtTrackEnd ? "Minuteur · fin du titre" : "Minuteur de sommeil"),
                  systemImage: "moon.zzz")
        }
    }

    private var sleepActive: Bool { player.sleepAt != nil || player.sleepAtTrackEnd }

    private var background: some View {
        ZStack {
            Theme.background
            if let video = videoURL {
                LoopingVideo(url: video, clock: { [player] in (player.livePosition, player.isPlaying, player.rate) })
                    .id(video)
                    .transition(.opacity)
                    .scaleEffect(1 + slideProgress * 0.06)
                // Darkens while sliding. A plain overlay is far cheaper than `.brightness`,
                // which would run a filter on every video frame.
                Color.black.opacity(Double(slideProgress) * 0.35)
                LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.22),
                                       .init(color: .clear, location: 0.4), .init(color: Theme.background.opacity(0.82), location: 0.64),
                                       .init(color: Theme.background, location: 0.88)],
                               startPoint: .top, endPoint: .bottom)
            } else if let url = player.current?.artworkURL, let image = ImageCache.blurred(url) {
                // Color taken from the artwork, like Spotify / Apple Music.
                LinearGradient(colors: [ArtworkColor.color(for: url), ArtworkColor.color(for: url).opacity(0.55), Theme.background],
                               startPoint: .top, endPoint: .bottom)
                    .id("tint-\(url.path)")
                    .transition(.opacity)
                GeometryReader { geo in
                    // Pre-blurred small image, stretched: looks like the old live blur, costs nothing per frame.
                    Image(uiImage: image).resizable().interpolation(.high).scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .opacity(0.4)
                }
                .id(url)
                .transition(.opacity)
            } else {
                Theme.gradient.opacity(0.25)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .top, endPoint: .bottom)
        }
        .clipShape(RoundedRectangle(cornerRadius: dragY > 0 ? min(dragY / 4, 28) : 0, style: .continuous))
        .animation(.easeInOut(duration: 0.45), value: player.current?.id)
        .animation(.easeInOut(duration: 0.45), value: videoURL)
        .ignoresSafeArea()
    }
}

/// One system AirPlay picker, kept in the player's hierarchy and opened from the ••• menu.
@MainActor
final class AirPlayPicker {
    static let shared = AirPlayPicker()
    let view: AVRoutePickerView = {
        let v = AVRoutePickerView()
        v.prioritizesVideoDevices = false
        return v
    }()

    func show() {
        // The picker's own button is nested a few levels down (varies by iOS version).
        func control(in v: UIView) -> UIControl? {
            for sub in v.subviews {
                if let c = sub as? UIControl { return c }
                if let c = control(in: sub) { return c }
            }
            return nil
        }
        guard let button = control(in: view) else { return }
        button.sendActions(for: .touchUpInside)
        button.sendActions(for: .primaryActionTriggered)
    }
}

struct AirPlayPickerHost: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let host = UIView()
        let picker = AirPlayPicker.shared.view
        picker.removeFromSuperview()
        picker.frame = host.bounds
        picker.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(picker)
        return host
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.tintColor = .secondaryLabel
        v.activeTintColor = UIColor(Theme.accent)
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

struct QueueView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let cur = player.current {
                    Section("En cours de lecture") {
                        HStack(spacing: 12) {
                            ArtworkView(url: cur.artworkURL, size: 44)
                            VStack(alignment: .leading) {
                                Text(cur.title).foregroundStyle(Theme.accent).lineLimit(1)
                                Text(cur.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    .listRowBackground(Theme.row)
                }
                Section("À suivre") {
                    if player.upcoming.isEmpty {
                        Text(player.repeatMode == .all ? "La liste reprendra au début." : "Rien après ce titre.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Array(player.upcoming.enumerated()), id: \.offset) { offset, t in
                        HStack(spacing: 12) {
                            ArtworkView(url: t.artworkURL, size: 44)
                            VStack(alignment: .leading) {
                                Text(t.title).lineLimit(1)
                                Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Text(formatTime(t.duration)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { Haptics.play(.rigid); player.jump(toUpcoming: offset) }
                    }
                    .onMove { player.moveUpcoming(from: $0, to: $1) }
                    .onDelete { player.removeUpcoming(at: $0) }
                }
                .listRowBackground(Theme.row)
            }
            .environment(\.editMode, .constant(.active))
            .themedBackground()
            .navigationTitle("File d'attente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

struct EqualizerView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var eq = player.equalizer
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Toggle(isOn: $eq.enabled) {
                        VStack(alignment: .leading) {
                            Text("Égaliseur").font(.headline)
                            Text(eq.enabled ? eq.presetName : "Désactivé").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    .sensoryFeedback(.selection, trigger: eq.enabled)
                    .padding()
                    .background(Theme.card, in: .rect(cornerRadius: 14))

                    // Presets
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Equalizer.presets) { p in
                                Button { eq.select(p) } label: {
                                    Text(p.name).font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 14).padding(.vertical, 8)
                                        .background(eq.enabled && eq.presetName == p.name ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.card), in: .capsule)
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                    }

                    // Curve + sliders
                    VStack(spacing: 10) {
                        EQCurve(gains: eq.gains).frame(height: 70).opacity(eq.enabled ? 1 : 0.3)
                        HStack(alignment: .bottom, spacing: 0) {
                            ForEach(0..<10, id: \.self) { i in
                                VStack(spacing: 8) {
                                    Text(String(format: "%+.0f", eq.gains[i])).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                    VerticalSlider(value: Binding(get: { eq.gains[i] }, set: { eq.set(band: i, gain: $0) }),
                                                   range: Equalizer.range)
                                        .frame(height: 200)
                                    Text(Equalizer.labels[i]).font(.caption2).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .disabled(!eq.enabled)
                        .opacity(eq.enabled ? 1 : 0.4)
                    }
                    .padding()
                    .background(Theme.card, in: .rect(cornerRadius: 14))

                    Button("Réinitialiser") { eq.select(Equalizer.presets[0]) }
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .themedBackground()
            .navigationTitle("Égaliseur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}

/// Thin vertical slider for EQ bands.
struct VerticalSlider: View {
    @Binding var value: Float
    let range: ClosedRange<Float>

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let frac = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            ZStack(alignment: .bottom) {
                Capsule().fill(.white.opacity(0.12)).frame(width: 4)
                Rectangle().fill(.white.opacity(0.25)).frame(width: 12, height: 1).offset(y: -h / 2)
                Circle().fill(.white).frame(width: 20, height: 20)
                    .shadow(radius: 3)
                    .offset(y: -frac * (h - 20))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let f = 1 - min(max((g.location.y - 10) / (h - 20), 0), 1)
                let v = range.lowerBound + Float(f) * (range.upperBound - range.lowerBound)
                let new = v.rounded()
                if new != value { Haptics.play(.selection) }
                value = new
            })
        }
    }
}

struct EQCurve: View {
    let gains: [Float]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pts = gains.enumerated().map { i, g in
                CGPoint(x: w * (CGFloat(i) + 0.5) / CGFloat(gains.count), y: h / 2 - CGFloat(g / 12) * (h / 2 - 4))
            }
            ZStack {
                Path { p in p.move(to: CGPoint(x: 0, y: h / 2)); p.addLine(to: CGPoint(x: w, y: h / 2)) }
                    .stroke(.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4]))
                Path { p in
                    guard let first = pts.first else { return }
                    p.move(to: first)
                    for i in 1..<pts.count {
                        let a = pts[i - 1], b = pts[i]
                        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                        p.addQuadCurve(to: mid, control: a)
                        if i == pts.count - 1 { p.addQuadCurve(to: b, control: b) }
                    }
                }
                .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
    }
}

/// Muted, full-bleed video (like Spotify Canvas), kept in sync with the music:
/// it follows the audio position (looping when the video is shorter), pause, seek and repeat.
///
/// Built to stay light on battery / heat:
/// - gapless loop with `AVPlayerLooper` (no freeze + exact seek at every loop);
/// - small drifts are corrected by nudging the playback rate, seeks only for big jumps;
/// - capped at 30 fps (videos above that are rendered at 30 fps);
/// - fully stopped and detached from the screen while the app is in the background.
struct LoopingVideo: UIViewRepresentable {
    let url: URL
    /// Live music position, whether it plays, and its speed (the video follows the speed too).
    let clock: () -> (time: Double, playing: Bool, rate: Float)

    static let maxFPS: Int32 = 30

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        let player = AVQueuePlayer()
        var clock: (() -> (time: Double, playing: Bool, rate: Float))?
        private var url: URL?
        private var looper: AVPlayerLooper?
        private var loadTask: Task<Void, Never>?
        private var duration: Double = 0
        private var timer: Timer?
        private var seeking = false
        private var appActive = UIApplication.shared.applicationState != .background
        private var observers: [NSObjectProtocol] = []

        override init(frame: CGRect) {
            super.init(frame: frame)
            player.isMuted = true
            player.automaticallyWaitsToMinimizeStalling = false
            player.audiovisualBackgroundPlaybackPolicy = .pauses
            player.preventsDisplaySleepDuringVideoPlayback = false
            playerLayer.player = player
            playerLayer.videoGravity = .resizeAspectFill
            let nc = NotificationCenter.default
            // No video decoding at all while the app is in the background (the music keeps going).
            observers.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.appActive = false
                    self.stop()
                    self.playerLayer.player = nil
                }
            })
            observers.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.appActive = true
                    self.playerLayer.player = self.player
                    self.start()
                }
            })
        }

        required init?(coder: NSCoder) { fatalError() }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
            timer?.invalidate()
            loadTask?.cancel()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { stop() } else { start() }
        }

        func load(_ url: URL) {
            guard url != self.url else { return }
            self.url = url
            loadTask?.cancel()
            looper?.disableLooping()
            looper = nil
            player.removeAllItems()
            duration = 0
            loadTask = Task { [weak self] in
                let asset = AVURLAsset(url: url)
                let item = AVPlayerItem(asset: asset)
                item.preferredForwardBufferDuration = 2
                if let track = try? await asset.loadTracks(withMediaType: .video).first,
                   let fps = try? await track.load(.nominalFrameRate), fps > Float(LoopingVideo.maxFPS) + 1,
                   let comp = try? await AVMutableVideoComposition.videoComposition(withPropertiesOf: asset) {
                    comp.frameDuration = CMTime(value: 1, timescale: LoopingVideo.maxFPS)
                    item.videoComposition = comp
                }
                let dur = (try? await asset.load(.duration))?.seconds ?? 0
                guard let self, !Task.isCancelled, self.url == url, dur.isFinite else { return }
                self.duration = dur
                self.looper = AVPlayerLooper(player: self.player, templateItem: item)
                self.start()
            }
        }

        func start() {
            timer?.invalidate()
            timer = nil
            guard appActive, window != nil, duration > 0 else { return }
            let t = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync() }
            }
            t.tolerance = 0.1
            RunLoop.main.add(t, forMode: .common)
            timer = t
            sync()
        }

        func stop() {
            timer?.invalidate()
            timer = nil
            player.pause()
        }

        private func sync() {
            guard appActive, let clock, duration > 0.5, let item = player.currentItem, item.status == .readyToPlay else { return }
            let (time, playing, speed) = clock()
            let target = time.truncatingRemainder(dividingBy: duration)
            let cur = player.currentTime().seconds
            guard cur.isFinite, !seeking else { return }
            // Signed drift (positive = video ahead), taking the loop point into account.
            var drift = cur - target
            if drift > duration / 2 { drift -= duration } else if drift < -duration / 2 { drift += duration }

            if playing {
                if abs(drift) > 0.6 {
                    // Big jump (seek, track change, repeat): seek once, a bit ahead to absorb the seek time.
                    seek(to: (target + 0.1 * Double(speed)).truncatingRemainder(dividingBy: duration), exact: false)
                    player.rate = speed
                } else if abs(drift) > 0.04 {
                    // Small drift: catch up smoothly by playing slightly faster / slower.
                    let correction = Float(max(-0.15, min(0.15, drift * 0.5)))
                    player.rate = speed * (1 - correction)
                } else if player.rate != speed {
                    player.rate = speed
                }
            } else {
                if player.rate != 0 { player.pause() }
                if abs(drift) > 0.08 { seek(to: target, exact: true) }
            }
        }

        private func seek(to t: Double, exact: Bool) {
            seeking = true
            let tol = exact ? CMTime.zero : CMTime(seconds: 0.05, preferredTimescale: 600)
            player.seek(to: CMTime(seconds: max(0, t), preferredTimescale: 600), toleranceBefore: tol, toleranceAfter: tol) { [weak self] _ in
                Task { @MainActor in self?.seeking = false }
            }
        }
    }

    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        v.backgroundColor = .black
        v.clock = clock
        v.load(url)
        return v
    }

    func updateUIView(_ v: PlayerView, context: Context) {
        v.clock = clock
        v.load(url)
    }

    static func dismantleUIView(_ v: PlayerView, coordinator: ()) {
        v.stop()
    }
}

/// "0,85×"
func speedLabel(_ r: Float) -> String {
    let s = String(format: "%.2f", r).replacingOccurrences(of: ".", with: ",")
    return (s.hasSuffix("0") ? String(s.dropLast()) : s) + "×"
}
