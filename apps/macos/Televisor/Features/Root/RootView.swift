import SwiftUI

/// The Mac's window: the sidebar and its screens, with the player laid
/// over all of it while a title plays. The player stays in the window
/// rather than taking the screen; the window's green button, a double
/// click or ⌃⌘F takes both full screen.
struct RootView: View {
    @Environment(AppModel.self) private var model

    /// Room for the sidebar beside four posters, and a hero tall enough to
    /// read; smaller windows cut the guide and the hero.
    private static let windowWidthMin: CGFloat = 980
    private static let windowHeightMin: CGFloat = 620

    var body: some View {
        ZStack {
            Canvas()
            content
            if let player = model.player, isPlayerOverlaid {
                PlayerView(controller: player)
                    // Picture in Picture needs the player view alive; it
                    // stays in the window, out of sight and out of reach.
                    .opacity(model.presentation == .fullScreen ? 1 : 0)
                    .allowsHitTesting(model.presentation == .fullScreen)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isPlayerOverlaid)
        .toolbar(removing: .title)
        .toolbarVisibility(isPlayerShown ? .hidden : .automatic, for: .windowToolbar)
        .frame(minWidth: Self.windowWidthMin, minHeight: Self.windowHeightMin)
        .task { await model.start() }
        .alert(
            model.alert?.title ?? "",
            isPresented: Binding(
                get: { model.alert != nil },
                set: { if !$0 { model.alert = nil } }
            ),
            presenting: model.alert
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { error in
            Text(error.explanation)
        }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .launching:
            LaunchView()
        case .signedOut:
            SignInView()
        case .unreachable(let failure):
            MessageView(
                title: failure.title,
                detail: failure.explanation,
                systemImage: failure.systemImage
            ) {
                Task { await model.start() }
            }
        case .signedIn:
            MainTabs()
                .id(model.libraryGeneration)
        }
    }

    /// The player is laid over the window, seen or in Picture in Picture.
    private var isPlayerOverlaid: Bool {
        model.player != nil && model.presentation != .docked
    }

    private var isPlayerShown: Bool {
        model.player != nil && model.presentation == .fullScreen
    }
}

/// The sidebar, as in the TV app on the Mac. Settings has its own window
/// (⌘,), as Mac apps do, so it is not a tab here.
private struct MainTabs: View {
    @Bindable private var router = AppRouter.shared

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Home", systemImage: "house", value: AppRouter.Destination.home) {
                NavigationStack { HomeView().browseDestinations() }
            }
            Tab("Live TV", systemImage: "dot.radiowaves.left.and.right", value: AppRouter.Destination.live) {
                LiveView()
            }
            Tab("Movies", systemImage: "film", value: AppRouter.Destination.movies) {
                NavigationStack { LibraryView(library: .movies).browseDestinations() }
            }
            Tab("Series", systemImage: "tv", value: AppRouter.Destination.series) {
                NavigationStack { LibraryView(library: .series).browseDestinations() }
            }
            Tab(value: AppRouter.Destination.search, role: .search) {
                NavigationStack(path: $router.searchPath) { SearchView().browseDestinations() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabViewSidebarHeader {
            Wordmark(size: 20)
                .padding(.vertical, 6)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// Closing the window quits: the app is one window around one stream,
/// and audio from a window nobody can see would be a bug.
final class TelevisorAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
