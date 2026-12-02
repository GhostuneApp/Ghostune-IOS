import SwiftData
import SwiftUI

enum AppTab: Hashable { case home, search, library }

struct RootView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(LibraryManager.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .home
    @State private var showNowPlaying = false
    @State private var router = Router()
    @State private var homePath: [ListRoute] = []
    @State private var searchPath: [ListRoute] = []
    @State private var libraryPath: [ListRoute] = []
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false

    var body: some View {
        TabView(selection: $tab) {
            Tab("Accueil", systemImage: "house.fill", value: .home) {
                NavigationStack(path: $homePath) { HomeView(tab: $tab).listRoutes() }
                    .miniPlayerInset { showNowPlaying = true }
            }
            Tab("Recherche", systemImage: "magnifyingglass", value: .search) {
                NavigationStack(path: $searchPath) { SearchView().listRoutes() }
                    .miniPlayerInset { showNowPlaying = true }
            }
            Tab("Bibliothèque", systemImage: "books.vertical.fill", value: .library) {
                NavigationStack(path: $libraryPath) { LibraryView().listRoutes() }
                    .miniPlayerInset { showNowPlaying = true }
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
            }
        }
        .alert("Spooky a un souci 👻", isPresented: Binding(get: { library.lastError != nil }, set: { if !$0 { library.lastError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(library.lastError ?? "") }
    }
}

extension RootView {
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

private struct MiniPlayerInset: ViewModifier {
    @Environment(AudioPlayer.self) private var player
    let onOpen: () -> Void

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if player.current != nil {
                MiniPlayer(onOpen: onOpen)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: player.current?.id)
    }
}

extension View {
    func miniPlayerInset(onOpen: @escaping () -> Void) -> some View {
        modifier(MiniPlayerInset(onOpen: onOpen))
    }
}

extension View {
    /// Pages a `ListRoute` can open (the list being played).
    func listRoutes() -> some View {
        navigationDestination(for: ListRoute.self) { ListRouteView(route: $0) }
    }
}
