import SwiftUI

/// Live TV on iPhone. Folded, it is a list of sources that drills into
/// channels, and a channel plays full screen. Unfolded, it is a guide with
/// the player docked beside it, so you can keep browsing while you watch:
/// on top in portrait, on the right in landscape.
struct LiveView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: GuideSource = .favorites

    /// Narrowest width that fits sources and channels side by side: the
    /// unfolded screen is about 670 points wide, the cover screen 466.
    private static let wideWidthMin: CGFloat = 600

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width >= Self.wideWidthMin
            Group {
                if isWide {
                    wide(isLandscape: proxy.size.width > proxy.size.height * 1.15)
                } else {
                    compact
                }
            }
            .onChange(of: isWide) { _, nowWide in
                // Folding the phone mid-stream carries the stream to full
                // screen instead of cutting it.
                if !nowWide && model.presentation == .docked {
                    model.presentation = .fullScreen
                }
            }
        }
        .background(Canvas())
        .animation(.snappy, value: model.player?.session.url)
        .onAppear {
            if !model.favorites.contains(where: { $0.kind == .live }) {
                selection = .all
            }
        }
    }

    // MARK: Folded

    private var compact: some View {
        CompactSourceList()
            .navigationTitle("Live TV")
            .navigationDestination(for: GuideSource.self) { source in
                channels(of: source, play: fullScreen)
                    .background(Canvas())
                    .navigationTitle(title(of: source))
                    .navigationBarTitleDisplayMode(.inline)
            }
    }

    // MARK: Unfolded

    @ViewBuilder
    private func wide(isLandscape: Bool) -> some View {
        if isLandscape {
            HStack(spacing: 0) {
                sources
                channels(of: selection, play: docked).id(selection)
                VStack(spacing: 14) {
                    PlayerStage()
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
            }
            .toolbar(.hidden, for: .navigationBar)
        } else {
            VStack(spacing: 0) {
                PlayerStage().padding(16)
                HStack(spacing: 0) {
                    sources
                    channels(of: selection, play: docked).id(selection)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var sources: some View {
        SourceList(selection: selection) { selection = $0 }
            .frame(width: 236)
            .background(.black.opacity(0.25))
    }

    @ViewBuilder
    private func channels(of source: GuideSource, play: @escaping (PlayRequest) -> Void) -> some View {
        if source == .sports {
            SportsGuide(onPlay: play)
        } else {
            ChannelList(source: source, onPlay: play)
        }
    }

    private func fullScreen(_ request: PlayRequest) {
        Task { await model.play(request) }
    }

    private func docked(_ request: PlayRequest) {
        Task { await model.play(request, docked: true) }
    }

    private func title(of source: GuideSource) -> String {
        switch source {
        case .favorites: "Favorites"
        case .recent: "Recently Watched"
        case .all: "All Channels"
        case .sports: "Sports Today"
        case .category(let category): RegionGroups.shortName(category)
        }
    }
}

/// The folded phone's list of sources: a plain iOS list, each row pushing
/// its channels. The sidebar-style `SourceList` suits the wide screens.
private struct CompactSourceList: View {
    @Environment(AppModel.self) private var model
    @State private var categories: [Category]?
    @State private var failure: BridgeError?

    var body: some View {
        List {
            Section {
                row("Favorites", systemImage: "heart.fill", source: .favorites)
                row("Sports Today", systemImage: "sportscourt.fill", source: .sports)
                row("Recently Watched", systemImage: "clock", source: .recent)
                row("All Channels", systemImage: "square.grid.3x3", source: .all)
            }
            if let categories {
                ForEach(RegionGroups(categories, preferred: model.region).groups) { group in
                    Section("\(group.region.flag)  \(group.region.name)") {
                        ForEach(group.categories) { category in
                            NavigationLink(RegionGroups.shortName(category), value: GuideSource.category(category))
                        }
                    }
                }
            } else if let failure {
                Text(failure.explanation).foregroundStyle(.secondary)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .task { await load() }
    }

    private func row(_ title: String, systemImage: String, source: GuideSource) -> some View {
        NavigationLink(value: source) {
            Label(title, systemImage: systemImage)
        }
    }

    private func load() async {
        guard categories == nil else { return }
        do {
            categories = try await Televisor.categories(.live)
        } catch let error as BridgeError {
            failure = error
        } catch {
            model.present(error)
        }
    }
}
