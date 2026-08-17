import SwiftUI

/// The horizontally paged photo strip on a destination card.
///
/// The next photo peeks in at the trailing edge on purpose. It is what tells you
/// there's more without needing a "3 of 6" label, and it's how print layouts
/// imply continuation. Paging snaps so you never end up half-way between two
/// photographs.
///
/// Tapping a photo shows its caption in place, handled by `CaptionablePhoto`.
struct PhotoCarouselView: View {
    let images: [ImageResult]
    var aspectRatio: Double = 4.0 / 5.0
    /// How much of the next photo shows at the edge.
    var peek: CGFloat = 22
    var cornerRadius: CGFloat = Theme.Metrics.photoCorner

    @State private var visibleID: String?

    var body: some View {
        VStack(spacing: 10) {
            if images.isEmpty {
                loadingStrip
            } else {
                strip
                pageIndicator
            }
        }
    }

    private var strip: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 10) {
                ForEach(images) { image in
                    CaptionablePhoto(image: image, cornerRadius: cornerRadius)
                        .containerRelativeFrame(.horizontal) { width, _ in
                            width - peek
                        }
                        .id(image.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $visibleID, anchor: .leading)
        .aspectRatio(aspectRatio, contentMode: .fit)
    }

    private var loadingStrip: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Theme.Palette.elevated)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                ProgressView()
                    .tint(Theme.Palette.tertiaryText)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Palette.hairline, lineWidth: 0.5)
            }
            .accessibilityLabel("Loading photos")
    }

    private var pageIndicator: some View {
        HStack(spacing: 5) {
            ForEach(images) { image in
                Capsule()
                    .fill(image.id == currentID ? Theme.Palette.primaryText.opacity(0.85) : Theme.Palette.hairline)
                    .frame(width: image.id == currentID ? 14 : 5, height: 5)
                    .animation(.snappy(duration: 0.25), value: currentID)
            }
        }
        .accessibilityHidden(true)
    }

    private var currentID: String? {
        visibleID ?? images.first?.id
    }
}

/// A two column photo wall with real aspect ratios preserved.
///
/// Columns are filled by whichever is currently shorter, so tall and wide
/// photographs interleave into something that reads like a spread rather than a
/// uniform thumbnail grid.
struct PhotoMosaic: View {
    let images: [ImageResult]
    var spacing: CGFloat = 10

    var body: some View {
        let columns = Self.balance(images)

        HStack(alignment: .top, spacing: spacing) {
            ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                VStack(spacing: spacing) {
                    ForEach(column) { image in
                        CaptionablePhoto(
                            image: image,
                            cornerRadius: 14,
                            showsHint: false,
                            isCompact: true
                        )
                        .aspectRatio(Self.clamped(image.aspectRatio), contentMode: .fit)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// Very wide panoramas and very tall crops both wreck a two column layout,
    /// so the extremes get pulled back toward something usable.
    private static func clamped(_ ratio: Double) -> Double {
        min(max(ratio, 0.62), 1.9)
    }

    private static func balance(_ images: [ImageResult]) -> [[ImageResult]] {
        var columns: [[ImageResult]] = [[], []]
        var heights: [Double] = [0, 0]

        for image in images {
            // Height for a unit width is 1 / aspectRatio.
            let cost = 1 / clamped(image.aspectRatio)
            let target = heights[0] <= heights[1] ? 0 : 1
            columns[target].append(image)
            heights[target] += cost
        }
        return columns
    }
}

#Preview("Carousel") {
    ScrollView {
        PhotoCarouselView(images: PhotoCarouselPreviewData.images)
            .padding(.horizontal, Theme.Metrics.screenPadding)
    }
    .background(Theme.Palette.ink)
    .preferredColorScheme(.dark)
}

#Preview("Mosaic") {
    ScrollView {
        PhotoMosaic(images: PhotoCarouselPreviewData.images)
            .padding(Theme.Metrics.screenPadding)
    }
    .background(Theme.Palette.ink)
    .preferredColorScheme(.dark)
}

private enum PhotoCarouselPreviewData {
    static let ratios: [Double] = [1.5, 0.75, 1.0, 1.78, 0.8]

    static let images: [ImageResult] = (0..<5).map { index in
        ImageResult(
            id: "carousel-preview-\(index)",
            providerID: index.isMultiple(of: 2) ? .wikimedia : .googlePlaces,
            aspectRatio: ratios[index],
            altText: "Sample photo \(index + 1)",
            caption: "A mountain massif of Flakstadøya island backgrounding the road to Nusfjord village, Lofoten, Nordland.",
            attribution: Attribution(
                authorName: "M. Okonkwo",
                sourceName: "Wikimedia Commons",
                license: .creativeCommons(.init(code: "CC BY-SA 4.0"))
            ),
            fidelity: index == 3 ? .nearby : .exact
        )
    }
}
