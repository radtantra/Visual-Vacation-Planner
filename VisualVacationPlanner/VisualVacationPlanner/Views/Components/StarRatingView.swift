import SwiftUI

/// Five stars, halves supported.
///
/// Small by design. The brief is that ratings are secondary to the photographs,
/// so this stays quiet next to the imagery rather than competing with it.
struct StarRatingView: View {
    let stars: Double
    var size: CGFloat = 11
    var tint: Color = Theme.Palette.star

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { index in
                let symbol = symbol(for: index)
                Image(systemName: symbol)
                    .font(.system(size: size))
                    .foregroundStyle(symbol == "star" ? Theme.Palette.tertiaryText : tint)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(stars.formatted(.number.precision(.fractionLength(0...1)))) out of 5")
    }

    private func symbol(for index: Int) -> String {
        let value = Double(index)
        if stars >= value { return "star.fill" }
        if stars >= value - 0.5 { return "star.leadinghalf.filled" }
        return "star"
    }
}

/// One category and its score, as it appears on a destination card.
struct RatingChip: View {
    let rating: CategoryRating

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: rating.category.systemImageName)
                .font(.system(size: 11))
                .foregroundStyle(Theme.Palette.secondaryText)
                .frame(width: 14)

            Text(rating.category.label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.Palette.secondaryText)

            StarRatingView(stars: rating.stars, size: 9)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rating.category.label): \(rating.stars.formatted()) out of 5. \(rating.reason)")
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 14) {
        ForEach([1.5, 2.0, 3.5, 4.0, 5.0], id: \.self) { value in
            StarRatingView(stars: value, size: 14)
        }
        Divider().overlay(Theme.Palette.hairline)
        ForEach(DestinationCatalog.faroeIslands.destination.topRatings(4)) { rating in
            RatingChip(rating: rating)
        }
    }
    .padding(32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Palette.ink)
}
