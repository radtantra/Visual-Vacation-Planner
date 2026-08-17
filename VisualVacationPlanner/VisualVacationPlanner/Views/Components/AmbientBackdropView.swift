import SwiftUI

/// The slow, drifting photo wall behind the prompt field.
///
/// Two things it must not do: distract from the text field, and keep animating
/// forever on someone's battery while they type a paragraph. So it cross-fades
/// on a long cycle, drifts almost imperceptibly, and respects Reduce Motion by
/// dropping the drift entirely.
///
/// These images come from the *ambience* registry, which tops out at
/// `.decorative` fidelity, nothing here is claiming to be anywhere.
struct AmbientBackdropView: View {
    let images: [ImageResult]

    /// Seconds each photo is held before the crossfade to the next.
    var interval: TimeInterval = 7

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var index = 0
    /// Latches true once and never resets. That's what keeps the drift from
    /// snapping back on the outgoing photo mid-crossfade, each image animates
    /// its own scale purely off `index` changing.
    @State private var hasBegunDrift = false

    var body: some View {
        ZStack {
            Theme.Palette.ink

            ForEach(Array(images.enumerated()), id: \.element.id) { offset, image in
                PhotoView(image: image)
                    .scaleEffect(scale(for: offset))
                    .animation(.easeInOut(duration: interval + 2.2), value: index)
                    .opacity(offset == index ? 1 : 0)
                    .animation(.easeInOut(duration: 2.2), value: index)
            }

            // Keeps the headline and field legible over any photo.
            // Light through the top two thirds so the photograph is the subject,
            // then deepening under the text block. The lower stops are heavier
            // than they look necessary: the small "Try" prompts sit there, and a
            // busy photo underneath them eats thin type alive.
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.50), location: 0),
                    .init(color: .black.opacity(0.20), location: 0.30),
                    .init(color: .black.opacity(0.62), location: 0.62),
                    .init(color: .black.opacity(0.90), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .task(id: images.count) {
            guard !images.isEmpty else { return }
            withAnimation(.easeInOut(duration: interval + 2.2)) {
                hasBegunDrift = true
            }
            guard images.count > 1 else { return }
            await cycle()
        }
    }

    /// A very slow Ken Burns push on whichever photo is currently visible.
    private func scale(for offset: Int) -> CGFloat {
        guard !reduceMotion, hasBegunDrift, offset == index else { return 1.0 }
        return 1.10
    }

    private func cycle() async {
        // `.task` is cancelled when the view goes away, so this stops as soon as
        // the user moves on to the results screen.
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }
            index = (index + 1) % images.count
        }
    }
}

#Preview {
    AmbientBackdropView(images: AmbientPreviewData.images)
}

private enum AmbientPreviewData {
    static let images: [ImageResult] = (0..<6).map { index in
        ImageResult(
            id: "ambient-preview-\(index)",
            providerID: .sample,
            aspectRatio: 9.0 / 16.0,
            altText: "Travel photograph",
            attribution: Attribution(sourceName: "Sample data", license: .creativeCommons(.init(code: "CC0"))),
            fidelity: .decorative,
            placeholderSeed: index * 7919
        )
    }
}
