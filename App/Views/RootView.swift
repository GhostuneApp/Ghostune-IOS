import SwiftData
import SwiftUI

enum AppTab: Hashable { case home, search, library }

struct RootView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(LibraryManager.self) private var library
    @Environment(UpdateChecker.self) private var updates
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .home
    @State private var showNowPlaying = false
    @State private var router = Router()
    @State private var homePath: [ListRoute] = []
    @State private var searchPath: [ListRoute] = []
    @State private var libraryPath: [ListRoute] = []
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false

    var body: some View {
        // System TabView (keeps each tab's navigation and scroll) with its bar hidden: the custom,
        // Spotify-like bar is drawn at the bottom of each tab instead.
        TabView(selection: $tab) {
            Tab("Accueil", systemImage: "house", value: .home) {
                NavigationStack(path: $homePath) { HomeView(tab: $tab).listRoutes() }
                    .bottomChrome(tab: $tab, onOpen: openPlayer, onReselect: popToRoot)
            }
            Tab("Recherche", systemImage: "magnifyingglass", value: .search) {
                NavigationStack(path: $searchPath) { SearchView().listRoutes() }
                    .bottomChrome(tab: $tab, onOpen: openPlayer, onReselect: popToRoot)
            }
            Tab("Bibliothèque", systemImage: "books.vertical", value: .library) {
                NavigationStack(path: $libraryPath) { LibraryView().listRoutes() }
                    .bottomChrome(tab: $tab, onOpen: openPlayer, onReselect: popToRoot)
            }
        }
        .sensoryFeedback(.selection, trigger: tab)
        .environment(router)
        // The player asked to open the list being played (tap on the title, like Spotify):
        // show it on the current tab, on top of its root page.
        .onChange(of: router.request) { _, route in
            guard let route else { return }
            router.request = nil
            switch tab {
            case .home: homePath = [route]
            case .search: searchPath = [route]
            case .library: libraryPath = [route]
            }
        }
        // Full screen (not a sheet): the player owns the whole display; swipe down still closes it.
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView()
                .environment(router)
                // Transparent so that pulling the player down reveals the app behind it.
                .presentationBackground(.clear)
        }
        // First launch: the onboarding covers everything until it is finished or skipped.
        .fullScreenCover(isPresented: Binding(get: { !onboardingDone }, set: { if !$0 { onboardingDone = true } })) {
            OnboardingView()
                .environment(library)
                .environment(player)
                .tint(Theme.accent)
                .hapticButtonStyle(.automatic)
        }
        .onOpenURL { url in
            // Opened by the share extension: import what was shared.
            if url.host() == "import" { importShared(); return }
            // tiktokplayer://add?url=<lien TikTok>  (pratique depuis un Raccourci iOS)
            guard url.host() == "add",
                  let link = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "url" })?.value
            else { return }
            tab = .library
            Task {
                do { try await library.addCollection(link: link) } catch { library.lastError = error.localizedDescription }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                importShared()
                library.fetchMissingVideos()
                Task { await library.autoSync() }
                Task { await updates.check() }
            }
        }
        // A new version is in the source: say so once, when the app opens (not over the onboarding).
        .sheet(isPresented: Binding(get: { updates.showPopup && onboardingDone }, set: { updates.showPopup = $0 })) {
            if let release = updates.available {
                UpdateSheet(release: release, currentVersion: updates.currentVersion)
                    .tint(Theme.accent)
            }
        }
        .alert("Spooky a un souci 👻", isPresented: Binding(get: { library.lastError != nil }, set: { if !$0 { library.lastError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(library.lastError ?? "") }
    }
}

extension RootView {
    fileprivate func openPlayer() { showNowPlaying = true }

    /// Tapping the selected tab again goes back to its root page.
    fileprivate func popToRoot(_ value: AppTab) {
        switch value {
        case .home: homePath = []
        case .search: searchPath = []
        case .library: libraryPath = []
        }
    }

    /// Imports the links shared from TikTok through the share sheet (see SharedInbox).
    fileprivate func importShared() {
        // During the onboarding, it receives the shared link itself (and shows the import).
        guard onboardingDone else { return }
        let links = SharedInbox.drain()
        guard !links.isEmpty else { return }
        tab = .library
        Task {
            for link in links {
                do { try await library.addCollection(link: link) } catch { library.lastError = error.localizedDescription }
            }
        }
    }
}

/// Mini player + custom tab bar, on a fade to the background (content scrolls under it, like Spotify).
private struct BottomChrome: View {
    @Environment(AudioPlayer.self) private var player
    @Binding var tab: AppTab
    let onOpen: () -> Void
    let onReselect: (AppTab) -> Void

    private static let items: [(AppTab, String, String, String)] = [
        (.home, "Accueil", "house", "house-fill"),
        (.search, "Recherche", "search", "search-bold"),
        (.library, "Bibliothèque", "library-big", "library-big-bold"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            if player.current != nil {
                MiniPlayer(onOpen: onOpen)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            // Grouped in the middle (not spread edge to edge): the three tabs stay within thumb reach.
            HStack(spacing: 28) {
                ForEach(Self.items, id: \.0) { value, title, icon, iconSelected in
                    let selected = tab == value
                    Button {
                        if selected { onReselect(value) } else { tab = value }
                    } label: {
                        VStack(spacing: 4) {
                            LucideIcon(selected ? iconSelected : icon, size: 22)
                                .frame(height: 26)
                            Text(title)
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(selected ? Color.white : Theme.textSecondary)
                        .frame(width: 84)
                        .padding(.top, 8)
                        .padding(.bottom, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TabButtonStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .background(alignment: .bottom) {
            // Spotify fade: opaque under the icons, fading out above the chrome (rows scroll under it).
            LinearGradient(stops: [
                .init(color: Theme.background.opacity(0), location: 0),
                .init(color: Theme.background.opacity(0.9), location: 0.3),
                .init(color: Theme.background, location: 0.55),
            ], startPoint: .top, endPoint: .bottom)
            .padding(.top, -40)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        .animation(.spring(duration: 0.35), value: player.current?.id)
    }
}

/// Slight shrink on press, no highlight (like Spotify's tab icons).
private struct TabButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    /// Custom tab bar + mini player under a tab's content; hides the system tab bar.
    fileprivate func bottomChrome(tab: Binding<AppTab>, onOpen: @escaping () -> Void, onReselect: @escaping (AppTab) -> Void) -> some View {
        modifier(BottomChromeModifier(tab: tab, onOpen: onOpen, onReselect: onReselect))
    }
}

/// Lays the chrome over the bottom of the tab and gives every scroll view inside (pushed pages
/// included) a bottom margin of its height. A `safeAreaInset` on the NavigationStack doesn't reach
/// the scroll views: short pages couldn't scroll their last items out from under the mini player.
private struct BottomChromeModifier: ViewModifier {
    @Binding var tab: AppTab
    let onOpen: () -> Void
    let onReselect: (AppTab) -> Void
    @State private var chromeHeight: CGFloat = 0
    @State private var keyboardShown = false

    func body(content: Content) -> some View {
        content
            .toolbarVisibility(.hidden, for: .tabBar)
            .contentMargins(.bottom, chromeHeight + 12, for: .scrollContent)
            .overlay(alignment: .bottom) {
                // Hidden while typing (like Spotify) rather than riding up on top of the keyboard.
                if !keyboardShown {
                    BottomChrome(tab: $tab, onOpen: onOpen, onReselect: onReselect)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { chromeHeight = $0 }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardShown = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardShown = false
            }
    }
}

extension View {
    /// Pages a `ListRoute` can open (the list being played).
    func listRoutes() -> some View {
        navigationDestination(for: ListRoute.self) { ListRouteView(route: $0) }
    }
}
