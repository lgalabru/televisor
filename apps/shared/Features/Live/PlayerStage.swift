import SwiftUI

/// The player docked beside the guide (the unfolded iPhone, the Mac), with
/// what's on under it, or an invitation to pick a channel.
struct PlayerStage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let player = model.player, model.presentation == .docked {
            VStack(alignment: .leading, spacing: 10) {
                DockedPlayer(controller: player)
                    .onDisappear {
                        // Leaving the screen (another tab) keeps the stream,
                        // full screen, rather than cutting it.
                        if model.presentation == .docked {
                            model.presentation = .fullScreen
                        }
                    }
                NowPlayingBar(request: player.session.request)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
        } else {
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .fill(Theme.raised)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    VStack(spacing: 10) {
                        Image(systemName: "play.tv").font(.system(size: 40, weight: .light))
                        Text("Pick a channel to watch it here").font(.callout)
                    }
                    .foregroundStyle(.secondary)
                }
        }
    }
}

/// Under the docked player: what's on, and the two ways out.
private struct NowPlayingBar: View {
    let request: PlayRequest
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 14) {
            Circle().fill(Theme.accent).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(request.name).font(.headline).lineLimit(1)
                if let subtitle = request.subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button {
                model.presentation = .fullScreen
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .accessibilityLabel("Full Screen")
            Button {
                withAnimation(.snappy) { model.stopPlayback() }
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Stop")
        }
        .buttonStyle(.glass)
    }
}
