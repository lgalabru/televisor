import SwiftUI

/// The menu bar: moving between screens, controlling the player, and
/// refreshing the library, each with the shortcut Mac apps use for it.
struct TelevisorCommands: Commands {
    let model: AppModel

    /// The same step as the player's own skip buttons.
    private static let skipSeconds: Int32 = 10

    var body: some Commands {
        // One window (see TelevisorApp): nothing to make new.
        CommandGroup(replacing: .newItem) {
            Button("Refresh Library") {
                Task { await model.refreshLibrary() }
            }
            .keyboardShortcut("r")
            .disabled(!isSignedIn)
        }
        CommandGroup(before: .sidebar) {
            destination("Home", .home, key: "1")
            destination("Live TV", .live, key: "2")
            destination("Movies", .movies, key: "3")
            destination("Series", .series, key: "4")
            destination("Search", .search, key: "f")
            Divider()
        }
        CommandMenu("Playback") {
            playbackCommands
        }
    }

    // Keys without modifiers work only while the player fills the window:
    // anywhere else they belong to text fields and lists.
    @ViewBuilder private var playbackCommands: some View {
        Button("Play/Pause") { model.player?.togglePlayPause() }
            .keyboardShortcut(.space, modifiers: [])
            .disabled(!isPlayerShown)
        Button("Skip Back 10 Seconds") { model.player?.skip(seconds: -Self.skipSeconds) }
            .keyboardShortcut(.leftArrow, modifiers: [])
            .disabled(!isPlayerShown || isLive)
        Button("Skip Forward 10 Seconds") { model.player?.skip(seconds: Self.skipSeconds) }
            .keyboardShortcut(.rightArrow, modifiers: [])
            .disabled(!isPlayerShown || isLive)
        Divider()
        Button("Close Player") { model.stopPlayback() }
            .keyboardShortcut(.cancelAction)
            .disabled(!isPlayerShown)
        Button("Stop") { model.stopPlayback() }
            .keyboardShortcut(".")
            .disabled(model.player == nil)
    }

    private func destination(_ title: String, _ tab: AppRouter.Destination, key: KeyEquivalent) -> some View {
        Button(title) { AppRouter.shared.tab = tab }
            .keyboardShortcut(key)
            .disabled(!isSignedIn)
    }

    private var isSignedIn: Bool {
        if case .signedIn = model.phase { return true }
        return false
    }

    private var isPlayerShown: Bool {
        model.player != nil && model.presentation == .fullScreen
    }

    private var isLive: Bool {
        model.player?.session.isLive ?? true
    }
}
