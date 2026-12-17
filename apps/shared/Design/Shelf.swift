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
                .font(.title3)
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
        }
        .focusGroup()
    }
}

#if os(tvOS)
private let shelfTitleSpacing: CGFloat = 20
private let liftRoom: CGFloat = 24
#else
private let shelfTitleSpacing: CGFloat = 8
private let liftRoom: CGFloat = 6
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
