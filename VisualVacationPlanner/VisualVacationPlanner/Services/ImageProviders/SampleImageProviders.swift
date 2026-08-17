import Foundation

/// Stands in for Google Places / Wikimedia until those are wired up.
///
/// Returns real `ImageResult` values with no `remoteURL`, which makes the views
/// fall back to their gradient placeholder, the same code path a real photo
/// takes before it decodes. So the sample build exercises production layout,
/// attribution overlays and fidelity badges; only the pixels are missing.
///
/// Output is derived from the place's `id`, so a given beach always produces the
/// same photo set across launches and the layout doesn't reshuffle under you.
struct SamplePlaceImageProvider: ImageProvider {
    let id = ImageProviderID.sample

    let capabilities = ImageProviderCapabilities(
        bestFidelity: .exact,
        supportsPlaceID: true,
        supportsGeoSearch: true,
        supportsFreeTextSearch: true,
        isFallbackOnly: true
    )

    /// Simulated network latency, so loading states are visible while we build.
    var latency: Duration = .milliseconds(350)

    func images(for query: ImageQuery, limit: Int) async throws -> [ImageResult] {
        guard let place = query.subject.placeRef else { throw ImageProviderError.notSupported }
        guard limit > 0 else { return [] }
        if latency > .zero { try? await Task.sleep(for: latency) }

        var generator = SeededGenerator(seed: UInt64(ImageResult.stableSeed(from: place.id)))
        let count = min(limit, Int.random(in: 4...6, using: &generator))

        return (0..<count).map { index in
            let seed = ImageResult.stableSeed(from: "\(place.id)#\(index)")
            return ImageResult(
                id: "sample:\(place.id):\(index)",
                providerID: .sample,
                remoteURL: nil,
                aspectRatio: Self.aspect(for: query.preferredOrientation, index: index, using: &generator),
                altText: "No photograph found for \(place.name)",
                // No author, and public domain so nothing is credited.
                //
                // These used to carry invented photographer names, which was
                // fine when the whole app was placeholders and actively
                // dishonest the moment real photography arrived: a colour field
                // attributed to a person who does not exist, sitting next to
                // genuine Wikimedia credits.
                attribution: Attribution(
                    sourceName: "No photograph found",
                    license: .publicDomain
                ),
                // Mostly exact, with a couple of weaker ones so the caveat chips
                // are actually visible while we're building.
                fidelity: Self.fidelity(forIndex: index, place: place),
                placeholderSeed: seed
            )
        }
    }

    private static func fidelity(forIndex index: Int, place: PlaceRef) -> SubjectFidelity {
        if !place.externalIDs.isEmpty && index < 3 { return .exact }
        switch index % 3 {
        case 0: return .exact
        case 1: return .nearby
        default: return .representative
        }
    }

    private static func aspect(
        for orientation: ImageQuery.Orientation,
        index: Int,
        using generator: inout SeededGenerator
    ) -> Double {
        let landscape = [3.0 / 2, 16.0 / 9, 4.0 / 3]
        let portrait = [2.0 / 3, 4.0 / 5, 9.0 / 16]
        switch orientation {
        case .landscape: return landscape[index % landscape.count]
        case .portrait: return portrait[index % portrait.count]
        case .any:
            // Mixed ratios on purpose, a uniform thumbnail wall is exactly the
            // look we're trying not to have.
            let all = landscape + portrait + [1.0]
            return all[Int.random(in: 0..<all.count, using: &generator)]
        }
    }


}

/// Wallpaper for the prompt screen. Tops out at `.decorative`, which is what
/// stops it ever being consulted for a real place, see
/// `ImageProviderCapabilities.canAttempt`. Unsplash will slot in here unchanged.
struct SampleAmbienceImageProvider: ImageProvider {
    let id = ImageProviderID.sample

    let capabilities = ImageProviderCapabilities(
        bestFidelity: .decorative,
        supportsPlaceID: false,
        supportsGeoSearch: false,
        supportsFreeTextSearch: true,
        isFallbackOnly: true
    )

    func images(for query: ImageQuery, limit: Int) async throws -> [ImageResult] {
        guard case .ambience(let articles) = query.subject else {
            throw ImageProviderError.notSupported
        }
        let key = articles.joined(separator: "+")
        return (0..<max(1, limit)).map { index in
            ImageResult(
                id: "ambience:\(key):\(index)",
                providerID: .sample,
                remoteURL: nil,
                aspectRatio: 9.0 / 16,
                altText: "Travel photograph",
                attribution: Attribution(
                    sourceName: "Sample data",
                    license: .creativeCommons(.init(code: "CC0"))
                ),
                fidelity: .decorative,
                placeholderSeed: ImageResult.stableSeed(from: "ambience-\(key)-\(index)")
            )
        }
    }
}

/// Small deterministic PRNG so sample output is reproducible across launches.
/// (`SystemRandomNumberGenerator` would reshuffle the layout on every run.)
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
