import SwiftUI

/// Renders one `ImageResult`.
///
/// Always draws the seeded gradient first, then fades the real photo in on top
/// once it loads. When a provider is unreachable that gradient is all you see,
/// which is a much better failure than an empty frame.
struct PhotoView: View {
    let image: ImageResult
    var contentMode: ContentMode = .fill

    var body: some View {
        PlaceholderGradient(seed: image.placeholderSeed)
            .overlay {
                if let url = image.thumbnailURL ?? image.remoteURL {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.35))) { phase in
                        if case .success(let loaded) = phase {
                            loaded
                                .resizable()
                                .aspectRatio(contentMode: contentMode)
                                .transition(.opacity)
                        }
                        // Failure and loading both fall through to the gradient
                        // underneath. A broken image is never worse than a
                        // plausible colour field.
                    }
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var parts = [image.caption ?? image.altText]
        if let caveat = image.fidelity.caveat { parts.append(caveat) }
        if image.attribution.license.requiresVisibleCredit {
            parts.append("Credit: \(image.attribution.creditLine)")
        }
        return parts.joined(separator: ". ")
    }
}

/// The credit line laid over a photo, plus a chip when we can't claim the photo
/// shows the exact place.
///
/// Not optional chrome. Most Commons photography is CC BY-SA, which requires
/// naming the photographer, and the fidelity chip is the honest half of the
/// product promise: it's how the app admits when it's showing you something
/// near the place rather than the place.
struct PhotoAttributionOverlay: View {
    let image: ImageResult
    var showsCaveat: Bool = true
    /// Small tiles can't fit a chip and a credit line without them colliding, so
    /// the compact form drops the chip and keeps the credit, which is the part
    /// we're actually obliged to show. Fidelity is still one tap away.
    var isCompact: Bool = false

    var body: some View {
        if isCompact {
            compactBody
        } else {
            fullBody
        }
    }

    private var compactBody: some View {
        Text(image.attribution.creditLine)
            .font(.system(size: 9))
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .background(alignment: .bottom) {
                LinearGradient(
                    colors: [.clear, .black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 44)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var fullBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            Spacer(minLength: 0)

            if showsCaveat, let caveat = image.fidelity.caveat {
                Text(caveat)
                    .font(.system(size: 10, weight: .semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.45), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
            }

            if image.attribution.license.requiresVisibleCredit {
                Text(image.attribution.creditLine)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.6), radius: 3, y: 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(10)
        .allowsHitTesting(false)
        .accessibilityHidden(true) // Already announced by PhotoView.
    }
}

/// The caption that rises over the bottom of a tapped photo.
struct CaptionPanel: View {
    let image: ImageResult

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let caveat = image.fidelity.caveat {
                Text(caveat)
                    .font(.system(size: 10, weight: .semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(Theme.Palette.accent)
            }

            Text(image.caption ?? image.altText)
                .font(.system(size: 14))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)

            Text(image.attribution.creditLine + " · " + image.attribution.license.shortName)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background {
            // Enough of a wash to read against any photograph, while still
            // letting the image show through.
            LinearGradient(
                colors: [.black.opacity(0), .black.opacity(0.82), .black.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
            .padding(.top, -44)
        }
    }
}

/// A photo you can tap to read what it actually shows.
///
/// The photo never moves and is never replaced: the caption rises over the
/// bottom of it, so you are always reading a description of something still in
/// front of you. Shared by the carousel and the detail grid so the interaction
/// is identical everywhere a photograph appears.
struct CaptionablePhoto: View {
    let image: ImageResult
    var cornerRadius: CGFloat = Theme.Metrics.photoCorner
    var showsHint: Bool = true
    /// Set on small tiles, where a chip and a credit line would overlap.
    var isCompact: Bool = false

    @State private var isCaptioned = false

    var body: some View {
        PhotoView(image: image)
            .overlay {
                PhotoAttributionOverlay(image: image, isCompact: isCompact)
                    .opacity(isCaptioned ? 0 : 1)
            }
            .overlay(alignment: .bottom) {
                if isCaptioned {
                    CaptionPanel(image: image)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay(alignment: .topTrailing) {
                if showsHint {
                    hint
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Palette.hairline, lineWidth: 0.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onTapGesture {
                withAnimation(.snappy(duration: 0.3)) { isCaptioned.toggle() }
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(isCaptioned ? "Hide caption" : "Show caption")
    }

    /// A small affordance so the tap target isn't invisible.
    private var hint: some View {
        Image(systemName: isCaptioned ? "xmark" : "text.alignleft")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white.opacity(0.95))
            .frame(width: 26, height: 26)
            .background(.black.opacity(0.35), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
            .padding(10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview {
    CaptionablePhoto(image: PhotoViewPreviewData.image)
        .aspectRatio(3 / 2, contentMode: .fit)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.ink)
        .preferredColorScheme(.dark)
}

private enum PhotoViewPreviewData {
    static let image = ImageResult(
        id: "preview-1",
        providerID: .wikimedia,
        aspectRatio: 3 / 2,
        altText: "Sea cliffs at dusk",
        caption: "The cliffs at Vestmanna seen from the water, with nesting fulmars on the ledges.",
        attribution: Attribution(
            authorName: "A. Lindqvist",
            sourceName: "Wikimedia Commons",
            license: .creativeCommons(.init(code: "CC BY-SA 4.0"))
        ),
        fidelity: .nearby
    )
}
