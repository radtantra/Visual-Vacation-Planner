import SwiftUI

/// One destination on page 2.
///
/// Photographs get the top of the card and most of its height; the name and one
/// line of deck sit underneath as caption material. Everything else that used to
/// live here (the star ratings, the reason it was picked, the itinerary button)
/// has moved to the detail screen, where there is room to justify it. This page
/// is for choosing on the pictures.
struct DestinationCardView: View {
    let destination: Destination
    let photos: [ImageResult]
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 0) {
                PhotoCarouselView(images: photos)

                header
                    .padding(.top, 18)

                Text(destination.headline)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Palette.primaryText.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                footer
                    .padding(.top, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens ratings, photos and the itinerary")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(destination.place.subtitle)
                .kickerStyle()

            Text(destination.name)
                .font(Theme.Typography.destinationName)
                .foregroundStyle(Theme.Palette.primaryText)
        }
    }

    /// Budget only. The best-time-to-visit line was competing with it for the
    /// same glance and losing.
    @ViewBuilder
    private var footer: some View {
        if let budget = destination.budget {
            Label(budget.formatted, systemImage: "creditcard")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
                .labelStyle(.titleAndIcon)
        }
    }
}

/// Presses the whole card back a little instead of flashing it. A photo dimming
/// under your thumb reads better than a highlight rectangle.
private struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}

#Preview {
    ScrollView {
        DestinationCardView(
            destination: DestinationCatalog.kotor.destination,
            photos: [],
            onOpen: {}
        )
        .padding(Theme.Metrics.screenPadding)
    }
    .background(Theme.Palette.ink)
    .preferredColorScheme(.dark)
}
