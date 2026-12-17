import AVKit
import SwiftUI

/// Full-screen playback in the system player, so the remote and touch
/// gestures work the way they do everywhere else on the device. On the
/// Mac it fills the window, which the viewer can take full screen.
struct PlayerView: View {
    let controller: any PlaybackController
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let system = controller as? PlayerController {
                SystemPlayer(controller: system)
                    .ignoresSafeArea()
                    #if os(macOS)
                    .modifier(WindowPlayerChrome(title: system.session.request) { model.stopPlayback() })
                    #endif
            } else if let vlc = controller as? VLCPlayerController {
                VLCPlayerScreen(controller: vlc) { model.stopPlayback() }
            }
        }
        .onDisappear {
            // Leaving full screen ends playback, unless it moved to
            // Picture in Picture or the docked pane.
            if model.presentation == .fullScreen {
                model.stopPlayback()
            }
        }
    }
}

/// The player docked inside a screen (the unfolded iPhone's Live TV):
/// inline controls, plus AVKit's own full-screen, AirPlay and PiP buttons.
struct DockedPlayer: View {
    let controller: any PlaybackController
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let system = controller as? PlayerController {
                SystemPlayer(controller: system)
            } else if let vlc = controller as? VLCPlayerController {
                VLCPlayerScreen(controller: vlc) { model.stopPlayback() }
            }
        }
            .aspectRatio(16 / 9, contentMode: .fit)
            .background(.black)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }
}

/// How the current stream is shown.
enum PlayerPresentation: Equatable {
    case fullScreen
    /// Inline in a screen, next to the guide.
    case docked
    /// Floating over other apps; the app's own player UI is gone.
    case pictureInPicture
}

/// Owns everything for one stream: the AVPlayer, the system player view
/// controller (kept alive through Picture in Picture), resume, metadata,
/// and the two ways playback ends.
@MainActor
final class PlayerController: NSObject, PlaybackController {
    let player: AVPlayer
    #if os(macOS)
    let playerView = AVPlayerView()
    #else
    let viewController = AVPlayerViewController()
    #endif
    let session: PlaybackSession
    /// Picture in Picture started (true) or stopped (false).
    var onPictureInPicture: ((Bool) -> Void)?
    /// The viewer tapped "back to app" on the PiP window.
    var onRestore: (() -> Void)?

    private let positions: PlaybackPositions
    private var timeObserver: Any?

    /// How often the position is saved: often enough that a crash or a
    /// power cut loses little, rarely enough to cost nothing.
    private static let saveInterval = CMTime(seconds: 10, preferredTimescale: 1)

    init(session: PlaybackSession, positions: PlaybackPositions) {
        self.session = session
        self.positions = positions
        let item = AVPlayerItem(url: session.url)
        #if !os(macOS)
        item.externalMetadata = Self.metadata(for: session.request)
        #endif
        // No cap on the buffer: panels deliver in bursts, and a small fixed
        // cushion (6 s, before) ran dry between them and stalled. Zero lets
        // AVFoundation size it from the network, as Apple's apps do.
        item.preferredForwardBufferDuration = 0
        // Resuming a paused live channel starts from a full buffer.
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = session.isLive
        player = AVPlayer(playerItem: item)
        // AirPlay hands the URL to the Apple TV, which streams it itself.
        // A remuxed title's URL is loopback, meaningless there: AirPlay
        // sends the rendered video instead.
        player.allowsExternalPlayback = !session.isRemuxed
        super.init()
        #if os(macOS)
        playerView.player = player
        playerView.controlsStyle = .floating
        playerView.allowsPictureInPicturePlayback = true
        playerView.showsFullScreenToggleButton = true
        playerView.pictureInPictureDelegate = self
        #else
        viewController.player = player
        #endif
        #if os(iOS)
        viewController.allowsPictureInPicturePlayback = true
        viewController.canStartPictureInPictureAutomaticallyFromInline = true
        viewController.delegate = self
        #endif
        if let start = session.startSeconds {
            player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
        }
        if !session.isLive {
            timeObserver = player.addPeriodicTimeObserver(
                forInterval: Self.saveInterval, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.savePosition() }
            }
        }
        player.play()
        #if !os(macOS)
        Task { await self.loadArtwork() }
        #endif
    }

    /// Ends when the title finishes or fails.
    func outcomes() -> AsyncStream<PlaybackOutcome> {
        AsyncStream { continuation in
            guard let item = player.currentItem else {
                continuation.finish()
                return
            }
            let ext = session.request.ext
            let ended = Task { @MainActor in
                let endings = NotificationCenter.default.notifications(
                    named: AVPlayerItem.didPlayToEndTimeNotification, object: item
                )
                for await _ in endings {
                    continuation.yield(.finished)
                    continuation.finish()
                    return
                }
            }
            let status = item.observe(\.status, options: [.new]) { item, _ in
                guard item.status == .failed else { return }
                let reason = PlayerController.describe(item.error, ext: ext)
                continuation.yield(.failed(reason))
                continuation.finish()
            }
            continuation.onTermination = { _ in
                ended.cancel()
                status.invalidate()
            }
        }
    }

    func stop() {
        savePosition()
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    func togglePlayPause() {
        if player.timeControlStatus == .paused {
            player.play()
        } else {
            player.pause()
        }
    }

    func skip(seconds delta: Int32) {
        guard !session.isLive else { return }
        let target = CMTimeAdd(player.currentTime(), CMTime(seconds: Double(delta), preferredTimescale: 600))
        // Past the end, AVFoundation stops at the end on its own.
        player.seek(to: CMTimeMaximum(target, .zero))
    }

    private func savePosition() {
        guard !session.isLive, let item = player.currentItem else { return }
        let duration = item.duration.seconds
        let seconds = player.currentTime().seconds
        guard duration.isFinite, seconds.isFinite else { return }
        positions.record(session.request.kind, session.request.id, seconds: seconds, duration: duration)
    }

    #if !os(macOS)
    // The info panel these feed exists on iOS and tvOS only; the Mac's
    // floating controls show no metadata.
    private func loadArtwork() async {
        guard let image = session.request.image, let url = URL(string: image),
              let data = await ImagePipeline.shared.data(for: url)
        else {
            // Artwork is decoration for the info panel; none is fine.
            return
        }
        let artwork = AVMutableMetadataItem()
        artwork.identifier = .commonIdentifierArtwork
        artwork.value = data as NSData
        artwork.dataType = kCMMetadataBaseDataType_JPEG as String
        player.currentItem?.externalMetadata.append(artwork)
    }

    private static func metadata(for request: PlayRequest) -> [AVMetadataItem] {
        var items: [AVMetadataItem] = []
        func add(_ identifier: AVMetadataIdentifier, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            item.extendedLanguageTag = "und"
            items.append(item)
        }
        let library: Library = request.kind == .live ? .live : .movies
        add(.commonIdentifierTitle, DisplayTitle(request.name, library: library).text)
        add(.iTunesMetadataTrackSubTitle, request.subtitle)
        add(.commonIdentifierDescription, request.summary)
        return items
    }
    #endif

    /// AVFoundation's errors name codecs and OSStatus codes; say what it
    /// means for the viewer instead.
    nonisolated static func describe(_ error: (any Error)?, ext: String?) -> String {
        // `ext` stays for callers' sake; containers AVFoundation can't open
        // never reach it: they go to the remuxer or VLC first (see
        // PlaybackEngine).
        _ = ext
        if let error = error as? URLError {
            return error.code == .userAuthenticationRequired
                ? "Your provider refused the stream. Your plan may allow fewer screens than are in use."
                : "The stream stopped answering. Check your connection and try again."
        }
        return "The stream didn’t start. It may be offline at your provider right now."
    }
}

#if os(iOS)
extension PlayerController: AVPlayerViewControllerDelegate {
    // The app dismisses its own full-screen cover (see AppModel), so the
    // view controller must not try to dismiss itself.
    nonisolated func playerViewControllerShouldAutomaticallyDismissAtPictureInPictureStart(
        _ playerViewController: AVPlayerViewController
    ) -> Bool {
        false
    }

    nonisolated func playerViewControllerWillStartPictureInPicture(
        _ playerViewController: AVPlayerViewController
    ) {
        MainActor.assumeIsolated { onPictureInPicture?(true) }
    }

    nonisolated func playerViewControllerDidStopPictureInPicture(
        _ playerViewController: AVPlayerViewController
    ) {
        MainActor.assumeIsolated { onPictureInPicture?(false) }
    }

    nonisolated func playerViewController(
        _ playerViewController: AVPlayerViewController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        MainActor.assumeIsolated { onRestore?() }
        completionHandler(true)
    }
}
#endif

#if os(macOS)
extension PlayerController: AVPlayerViewPictureInPictureDelegate {
    // The app hides its own player while the floating window plays (see
    // AppModel), so the view must not try to close anything itself.
    nonisolated func playerViewShouldAutomaticallyDismissAtPicture(inPictureStart playerView: AVPlayerView) -> Bool {
        false
    }

    nonisolated func playerViewWillStartPicture(inPicture playerView: AVPlayerView) {
        MainActor.assumeIsolated { onPictureInPicture?(true) }
    }

    nonisolated func playerViewDidStopPicture(inPicture playerView: AVPlayerView) {
        MainActor.assumeIsolated { onPictureInPicture?(false) }
    }

    nonisolated func playerView(
        _ playerView: AVPlayerView,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        MainActor.assumeIsolated { onRestore?() }
        completionHandler(true)
    }
}

/// The controller's long-lived AVPlayerView, placed in SwiftUI. Reusing
/// one instance is what lets Picture in Picture outlive the screen that
/// started it.
private struct SystemPlayer: NSViewRepresentable {
    let controller: PlayerController

    func makeNSView(context: Context) -> AVPlayerView {
        controller.playerView
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {}
}

/// The title and a way back over the Mac's in-window player, shown while
/// the pointer moves and fading with AVKit's own controls. The window has
/// no Menu button or swipe to leave the player, so it needs its own.
private struct WindowPlayerChrome: ViewModifier {
    let title: PlayRequest
    let onClose: () -> Void
    @State private var isShown = true
    @State private var hideTask: Task<Void, Never>?

    /// About as long as AVKit's floating controls stay up.
    private static let timeout: Duration = .seconds(3)

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) {
                if isShown {
                    header.transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: isShown)
            .onContinuousHover { phase in
                switch phase {
                case .active: show()
                case .ended: hide()
                }
            }
            .onAppear(perform: show)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button(action: onClose) {
                Image(systemName: "chevron.backward")
                    .font(.title3.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Close Player")
            VStack(alignment: .leading, spacing: 2) {
                Text(DisplayTitle(title.name, library: title.kind == .live ? .live : .movies).text)
                    .font(.headline)
                    .lineLimit(1)
                if let subtitle = title.subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .shadow(color: .black.opacity(0.6), radius: 8)
        }
        .foregroundStyle(.white)
        // Clear of the window's traffic lights.
        .padding(.top, 44)
        .padding(.leading, 20)
    }

    private func show() {
        isShown = true
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: Self.timeout)
            if !Task.isCancelled { isShown = false }
        }
    }

    private func hide() {
        hideTask?.cancel()
        isShown = false
    }
}
#else
/// The controller's long-lived AVPlayerViewController, placed in SwiftUI.
/// Reusing one instance is what lets Picture in Picture outlive the screen
/// that started it.
private struct SystemPlayer: UIViewControllerRepresentable {
    let controller: PlayerController

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        controller.viewController
    }

    func updateUIViewController(_ viewController: AVPlayerViewController, context: Context) {}
}
#endif
