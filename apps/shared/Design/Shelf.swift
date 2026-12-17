import SwiftUI

/// A titled horizontal row, the basic unit of every tvOS browse screen.
/// The row is a focus section, so swiping up or down from anywhere in it
/// lands on the nearest card of the next row instead of skipping rows.
struct Shelf<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: shelfTitleSpacing) {
            Text(title)
                .font(Theme.shelfTitle)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, Theme.contentInset)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: Theme.itemSpacing) {
                    content
                }
                .padding(.horizontal, Theme.contentInset)
                // Room for the lifted card and its shadow.
                .padding(.vertical, liftRoom)
            }
            .scrollClipDisabled()
            .scrollIndicators(.hidden)
            #if os(macOS)
            .modifier(ShelfPaging())
            #endif
        }
        .focusGroup()
    }
}

#if os(tvOS)
private let shelfTitleSpacing: CGFloat = 20
private let liftRoom: CGFloat = 24
#elseif os(macOS)
private let shelfTitleSpacing: CGFloat = 10
private let liftRoom: CGFloat = 14
#else
private let shelfTitleSpacing: CGFloat = 8
private let liftRoom: CGFloat = 6
#endif

#if os(macOS)
/// Arrows at both ends of a shelf, shown while the pointer is over it, as
/// in the TV app on the Mac: a mouse wheel scrolls only vertically, so
/// without them a row would be stuck at its first screen.
private struct ShelfPaging: ViewModifier {
    @State private var position = ScrollPosition(edge: .leading)
    @State private var geometry = Geometry(offset: 0, contentWidth: 0, visibleWidth: 0)
    @State private var isHovered = false

    private struct Geometry: Equatable {
        let offset: CGFloat
        let contentWidth: CGFloat
        let visibleWidth: CGFloat

        var offsetMax: CGFloat { max(contentWidth - visibleWidth, 0) }
    }

    /// Share of the visible width one click moves: the last card or two
    /// stay on screen, so the viewer keeps their place.
    private static let pageShare: CGFloat = 0.8

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Geometry.self) { scroll in
                Geometry(
                    offset: scroll.contentOffset.x,
                    contentWidth: scroll.contentSize.width,
                    visibleWidth: scroll.containerSize.width
                )
            } action: { _, new in
                geometry = new
            }
            .overlay(alignment: .leading) {
                arrow("chevron.left", label: "Previous", isShown: geometry.offset > 1, direction: -1)
            }
            .overlay(alignment: .trailing) {
                arrow("chevron.right", label: "Next", isShown: geometry.offset < geometry.offsetMax - 1, direction: 1)
            }
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.15), value: isHovered)
    }

    @ViewBuilder
    private func arrow(_ symbol: String, label: String, isShown: Bool, direction: CGFloat) -> some View {
        if isHovered && isShown {
            Button {
                page(direction)
            } label: {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel(label)
            .padding(.horizontal, 8)
            .transition(.opacity)
        }
    }

    private func page(_ direction: CGFloat) {
        assert(direction == 1 || direction == -1, "a page is one step either way")
        let target = geometry.offset + direction * geometry.visibleWidth * Self.pageShare
        let clamped = min(max(target, 0), geometry.offsetMax)
        withAnimation(.smooth(duration: 0.45)) {
            position.scrollTo(x: clamped)
        }
    }
}
#endif

/// A shelf with the same artwork and caption slots as its loaded cards.
/// It has no focusable controls, so loading cannot steal the TV's focus.
struct ShelfPlaceholder: View {
    enum Kind {
        case poster, wide, channel

        var width: CGFloat {
            switch self {
            case .poster: Theme.posterWidth
            case .wide: Theme.wideWidth
            case .channel: Theme.channelWidth
            }
        }

        var height: CGFloat {
            switch self {
            case .poster: Theme.posterHeight
            case .wide: Theme.wideHeight
            case .channel: Theme.channelHeight
            }
        }
    }

    let title: String
    let kind: Kind
    /// Six cards cover the widest supported screen without loading artwork.
    private static let cardsMax = 6

    var body: some View {
        Shelf(title: title) {
            ForEach(0..<Self.cardsMax, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 18) {
                    RoundedRectangle(cornerRadius: Theme.cornerRadius)
                        .fill(Theme.raised)
                        .frame(width: kind.width, height: kind.height)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Loading title").font(.callout).fontWeight(.medium)
                        Text("Loading details").font(.caption)
                    }
                    .lineLimit(1)
                    .frame(width: kind.width, alignment: .leading)
                }
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading \(title)")
    }
}

/// Shown while the first page of a screen loads.
struct LoadingView: View {
    var label = "Loading"

    var body: some View {
        VStack(spacing: 24) {
            ProgressView()
            Text(label).font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A full-screen message with an optional retry.
struct MessageView: View {
    let title: String
    let detail: String
    var systemImage = "tv"
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: systemImage)
                .font(.system(size: Theme.iconSize, weight: .light))
                .foregroundStyle(.secondary)
            Text(title).font(.title2).fontWeight(.semibold)
                .multilineTextAlignment(.center)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 900)
            if let retry {
                Button("Try Again", action: retry).padding(.top, 12)
            }
        }
        .padding(.horizontal, Theme.contentInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
