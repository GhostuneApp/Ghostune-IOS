import SwiftData
import SwiftUI

@main
struct TikTokPlayerApp: App {
    let container: ModelContainer
    @State private var library: LibraryManager
    @State private var player = AudioPlayer()
    @State private var updates = UpdateChecker()

    init() {
        let container = try! ModelContainer(for: Track.self, TTCollection.self, Playlist.self)
        self.container = container
        _library = State(initialValue: LibraryManager(context: container.mainContext))
        // People who already have a library skip the first-launch onboarding.
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: OnboardingView.doneKey),
           ((try? container.mainContext.fetchCount(FetchDescriptor<TTCollection>())) ?? 0) > 0 {
            defaults.set(true, forKey: OnboardingView.doneKey)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .environment(player)
                .environment(updates)
                .tint(Theme.accent)
                .hapticButtonStyle(.automatic)
                .preferredColorScheme(.dark)
                .onAppear {
                    let lib = library
                    player.onTrackStarted = { id in lib.recordPlay(id) }
                    // Picks up where you left off (paused), like Spotify.
                    player.restoreState { lib.findTrack($0)?.playable }
                }
        }
        .modelContainer(container)
    }
}

enum Theme {
    /// Spooky lavender: the one tint for everything interactive (play, active filter, current sound, active options).
    static let accent = Color(red: 0.702, green: 0.545, blue: 1.0)          // #B38BFF
    /// Dark violet ink used on top of the accent (play glyph on the violet button, active chip text).
    static let accentInk = Color(red: 0.102, green: 0.063, blue: 0.188)     // #1A1030
    /// Blue-violet partner used in gradients.
    static let secondary = Color(red: 0.45, green: 0.45, blue: 0.98)
    /// Night navy of the logo background.
    static let night = Color(red: 0.08, green: 0.01, blue: 0.17)
    static let gradient = LinearGradient(colors: [secondary, accent], startPoint: .topLeading, endPoint: .bottomTrailing)
    /// App background: near-black tinted with Spooky's night violet.
    static let background = Color(red: 0.047, green: 0.039, blue: 0.071)   // #0C0A12
    /// Raised surfaces (tiles, banners): one step above the background.
    static let card = Color(red: 0.090, green: 0.078, blue: 0.122)         // #17141F
    /// Second step: chips, symbol covers, rows of grouped lists.
    static let row = Color(red: 0.133, green: 0.118, blue: 0.173)          // #221E2C
    /// Text on the violet ground, a step down from white.
    static let textSecondary = Color(red: 0.647, green: 0.624, blue: 0.706) // #A59FB4
    /// Destructive actions (delete, revert): soft coral, not system red.
    static let danger = Color(red: 1.0, green: 0.478, blue: 0.522)           // #FF7A85
}

extension View {
    /// Charcoal background for a whole screen (lists and scroll views included).
    func themedBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
    }
}
