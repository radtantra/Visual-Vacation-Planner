import SwiftUI

/// The soft, out-of-focus colour field shown in place of a photo.
///
/// Two jobs, one implementation. In production it's the loading state, an image
/// fades in over it once it decodes. Right now, with no live provider, it *is*
/// the image. That's why it's built to look like a blurred photograph rather
/// than a grey box: sample data still has to be judgeable as a layout.
///
/// Colours are derived from `ImageResult.placeholderSeed`, so a given photo is
/// always the same colour and the grid stays visually stable between renders.
struct PlaceholderGradient: View {
    let seed: Int

    var body: some View {
        let ramp = Self.ramp(for: seed)
        let blobs = Self.blobs(for: seed)

        ZStack {
            LinearGradient(
                colors: ramp,
                startPoint: Self.startPoint(for: seed),
                endPoint: Self.endPoint(for: seed)
            )

            // Two soft light sources give the field some depth, which is what
            // stops it reading as a flat gradient.
            ForEach(Array(blobs.enumerated()), id: \.offset) { _, blob in
                RadialGradient(
                    colors: [blob.color.opacity(0.55), blob.color.opacity(0)],
                    center: blob.center,
                    startRadius: 0,
                    endRadius: blob.radius
                )
                .blendMode(.screen)
            }

            // Horizon-ish darkening at the bottom, the way most landscape photos
            // actually fall.
            LinearGradient(
                colors: [.clear, .black.opacity(0.28)],
                startPoint: .center,
                endPoint: .bottom
            )
        }
        .drawingGroup()
    }

    // MARK: - Derivation

    /// Curated ramps rather than random hues, random colour picks look like a
    /// bug, and these are the palettes travel photography actually lands in.
    private static let ramps: [[Color]] = [
        // Cold north Atlantic
        [Color(red: 0.16, green: 0.26, blue: 0.34), Color(red: 0.35, green: 0.47, blue: 0.51), Color(red: 0.62, green: 0.68, blue: 0.66)],
        // Dusk over water
        [Color(red: 0.20, green: 0.16, blue: 0.31), Color(red: 0.55, green: 0.31, blue: 0.36), Color(red: 0.89, green: 0.57, blue: 0.38)],
        // Dry hills, late light
        [Color(red: 0.33, green: 0.27, blue: 0.18), Color(red: 0.66, green: 0.52, blue: 0.32), Color(red: 0.87, green: 0.76, blue: 0.56)],
        // Deep forest
        [Color(red: 0.09, green: 0.20, blue: 0.17), Color(red: 0.22, green: 0.38, blue: 0.29), Color(red: 0.51, green: 0.62, blue: 0.44)],
        // Tropical shallows
        [Color(red: 0.09, green: 0.33, blue: 0.40), Color(red: 0.25, green: 0.60, blue: 0.62), Color(red: 0.72, green: 0.85, blue: 0.79)],
        // Volcanic rock and moss
        [Color(red: 0.13, green: 0.13, blue: 0.15), Color(red: 0.30, green: 0.32, blue: 0.30), Color(red: 0.47, green: 0.55, blue: 0.42)],
        // Terracotta town
        [Color(red: 0.29, green: 0.15, blue: 0.13), Color(red: 0.62, green: 0.33, blue: 0.24), Color(red: 0.88, green: 0.69, blue: 0.51)],
        // Alpine morning
        [Color(red: 0.22, green: 0.29, blue: 0.42), Color(red: 0.47, green: 0.57, blue: 0.70), Color(red: 0.83, green: 0.87, blue: 0.91)],
    ]

    private struct Blob {
        var color: Color
        var center: UnitPoint
        var radius: CGFloat
    }

    static func ramp(for seed: Int) -> [Color] {
        ramps[abs(seed) % ramps.count]
    }

    /// The dominant colour of a placeholder, for tinting chrome around it.
    static func dominantColor(for seed: Int) -> Color {
        ramp(for: seed)[1]
    }

    private static func blobs(for seed: Int) -> [Blob] {
        let ramp = ramp(for: seed)
        let a = fraction(seed, salt: 11)
        let b = fraction(seed, salt: 29)
        return [
            Blob(
                color: ramp[2],
                center: UnitPoint(x: 0.15 + a * 0.7, y: 0.1 + b * 0.35),
                radius: 190
            ),
            Blob(
                color: ramp[0],
                center: UnitPoint(x: 0.9 - b * 0.6, y: 0.6 + a * 0.35),
                radius: 240
            ),
        ]
    }

    private static func startPoint(for seed: Int) -> UnitPoint {
        fraction(seed, salt: 3) > 0.5 ? .topLeading : .top
    }

    private static func endPoint(for seed: Int) -> UnitPoint {
        fraction(seed, salt: 7) > 0.5 ? .bottomTrailing : .bottom
    }

    /// Deterministic 0...1 value from a seed and a salt.
    private static func fraction(_ seed: Int, salt: Int) -> CGFloat {
        CGFloat((abs(seed) &* 2_654_435_761 &+ salt) % 1_000) / 1_000
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: [.init(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
            ForEach(0..<24, id: \.self) { index in
                PlaceholderGradient(seed: index * 977)
                    .frame(height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding()
    }
    .background(Theme.Palette.ink)
}
