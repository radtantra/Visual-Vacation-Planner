import SwiftUI

/// Visual constants.
///
/// The app is dark-first and photo-first: a dark ground makes photographs read
/// as the subject rather than as illustrations of the text around them, which is
/// the whole point. Type is serif for anything editorial and a wide-tracked
/// uppercase sans for labels, the travel-magazine pairing.
enum Theme {

    enum Palette {
        /// Near-black with a little warmth, so photos don't look pasted onto a void.
        static let ink = Color(red: 0.055, green: 0.055, blue: 0.067)
        static let elevated = Color(red: 0.098, green: 0.102, blue: 0.118)
        static let accent = Color(red: 0.910, green: 0.541, blue: 0.388)
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.66)
        static let tertiaryText = Color.white.opacity(0.42)
        static let hairline = Color.white.opacity(0.12)
        static let star = Color(red: 0.976, green: 0.784, blue: 0.404)
    }

    enum Metrics {
        static let screenPadding: CGFloat = 20
        static let cardCorner: CGFloat = 22
        static let photoCorner: CGFloat = 18
        static let cardSpacing: CGFloat = 32
    }

    enum Typography {
        /// Big editorial headings.
        static func display(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
            .system(size: size, weight: weight, design: .serif)
        }

        static let destinationName = display(30, weight: .medium)
        static let screenTitle = display(38, weight: .regular)
        static let headline = display(19)
        static let body = Font.system(size: 15, weight: .regular)
        static let caption = Font.system(size: 12, weight: .regular)

        /// Wide-tracked uppercase, kickers, region lines, section labels.
        static let label = Font.system(size: 11, weight: .semibold)
    }
}

extension View {
    /// Uppercase, letter-spaced label styling used for kickers and region lines.
    func kickerStyle(color: Color = Theme.Palette.tertiaryText) -> some View {
        self
            .font(Theme.Typography.label)
            .textCase(.uppercase)
            .tracking(1.4)
            .foregroundStyle(color)
    }
}
