import SwiftUI

/// Live TV on the Mac: sources, channels with what's on, and the player
/// docked beside them, so the viewer keeps browsing while they watch, as
/// on the unfolded iPhone. A channel plays in place; the stage's expand
/// button gives it the whole window.
struct LiveView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: GuideSource = .favorites

    /// Category names ("FR| GÉNÉRAL HD/4K") fit on one line.
    private static let sourcesWidth: CGFloat = 230
    /// A channel row keeps its logo, its name and the programme's times.
    private static let channelsWidthMin: CGFloat = 340
    private static let channelsWidthMax: CGFloat = 520
    /// The docked player stays large enough to watch.
    private static let stageWidthMin: CGFloat = 380

    var body: some View {
        HStack(spacing: 0) {
            SourceList(selection: selection) { selection = $0 }
                .frame(width: Self.sourcesWidth)
                .background(.black.opacity(0.25))
            channels
                .id(selection)
                .frame(minWidth: Self.channelsWidthMin, maxWidth: Self.channelsWidthMax)
            VStack(spacing: 14) {
                PlayerStage()
                Spacer(minLength: 0)
            }
            .frame(minWidth: Self.stageWidthMin, maxWidth: .infinity)
            .padding(20)
        }
        .background(Canvas())
        .animation(.snappy, value: model.player?.session.url)
        .onAppear {
            if !model.favorites.contains(where: { $0.kind == .live }) {
                selection = .all
            }
        }
    }

    @ViewBuilder private var channels: some View {
        if selection == .sports {
            SportsGuide(onPlay: play)
        } else {
            ChannelList(source: selection, onPlay: play)
        }
    }

    private func play(_ request: PlayRequest) {
        Task { await model.play(request, docked: true) }
    }
}
