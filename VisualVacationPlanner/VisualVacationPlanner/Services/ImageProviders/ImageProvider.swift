import Foundation

/// What we're asking for photos of.
///
/// The split between `.place` and `.ambience` is the load-bearing distinction in
/// this whole layer. `.place` is a factual claim, these photos will be shown as
/// evidence of somewhere real, and must be attributed. `.ambience` is decoration
/// behind the prompt field, where nobody is being told anything about anywhere.
/// Keeping them as separate cases means a stock-photo provider physically cannot
/// end up answering a question about a specific hotel.
enum ImageSubject: Hashable, Sendable {
    case place(PlaceRef)
    /// Wallpaper, identified by the source articles to pull lead photos from.
    /// Real photographs of real places, but shown as scenery rather than as a
    /// claim about anywhere in particular.
    case ambience(articles: [String])

    var placeRef: PlaceRef? {
        if case .place(let ref) = self { return ref }
        return nil
    }
}

/// A request for images.
struct ImageQuery: Hashable, Sendable {
    var subject: ImageSubject

    /// Results below this bar are discarded. Defaults are set by the two
    /// convenience constructors below rather than by callers, so nobody has to
    /// remember the rule.
    var minimumFidelity: SubjectFidelity

    /// A hint, not a filter, providers return what they have, and the grid uses
    /// real aspect ratios to build a varied layout.
    var preferredOrientation: Orientation

    enum Orientation: Hashable, Sendable {
        case any
        case landscape
        case portrait
    }

    /// Photos of a real place, shown to inform a decision. Nothing below
    /// `.representative` is acceptable here.
    static func place(
        _ ref: PlaceRef,
        minimumFidelity: SubjectFidelity = .representative,
        orientation: Orientation = .any
    ) -> ImageQuery {
        ImageQuery(
            subject: .place(ref),
            minimumFidelity: minimumFidelity,
            preferredOrientation: orientation
        )
    }

    /// Wallpaper. No claim is made about where these were taken.
    static func ambience(
        articles: [String],
        orientation: Orientation = .portrait
    ) -> ImageQuery {
        ImageQuery(
            subject: .ambience(articles: articles),
            minimumFidelity: .decorative,
            preferredOrientation: orientation
        )
    }
}

/// What a given provider is actually able to do.
///
/// The registry reads this to decide who to ask, so adding Google Places later
/// is a matter of registering it with `bestFidelity: .exact`, no call site
/// changes anywhere.
struct ImageProviderCapabilities: Hashable, Sendable {
    /// The best claim this provider can ever support. Unsplash tops out at
    /// `.decorative` no matter how good its search is, because its photos aren't
    /// tied to locations.
    var bestFidelity: SubjectFidelity

    /// Can look a place up by a stable external ID, the only way to get
    /// `.exact`.
    var supportsPlaceID: Bool = false

    /// Can search by coordinate and radius.
    var supportsGeoSearch: Bool = false

    /// Can only do keyword search.
    var supportsFreeTextSearch: Bool = true

    /// Rough ceiling, so the registry can avoid hammering a provider we're
    /// nearly out of budget on. Enforced properly server-side later.
    var requestsPerMinute: Int?

    /// Only consult this provider when every other one came back empty.
    ///
    /// This exists because of a specific failure. The sample provider invents
    /// plausible photographer names to go with its gradients, so when it was
    /// used to top up a short result from Wikimedia, a real gallery ended up
    /// with one colour field in it credited to a person who does not exist.
    /// A partial set of real photographs is always better than a padded one.
    var isFallbackOnly: Bool = false

    /// Suitable for wallpaper only.
    var isDecorativeOnly: Bool { bestFidelity == .decorative }

    /// Whether this provider could possibly satisfy the query's fidelity floor.
    func canAttempt(_ query: ImageQuery) -> Bool {
        guard bestFidelity >= query.minimumFidelity else { return false }
        switch query.subject {
        case .ambience:
            return supportsFreeTextSearch
        case .place(let ref):
            if supportsPlaceID && !ref.externalIDs.isEmpty { return true }
            if supportsGeoSearch && ref.coordinate != nil { return true }
            return supportsFreeTextSearch
        }
    }
}

/// A source of photos.
///
/// Deliberately narrow. Everything provider-specific, API keys, pagination,
/// licence filtering, converting a Flickr `owner` into an `Attribution`, stays
/// behind this and never leaks into view models. In production most conformers
/// will be thin clients pointed at our own backend rather than at the upstream
/// API directly, so keys stay off the device and lookups can be cached
/// server-side; the protocol is the same either way.
protocol ImageProvider: Sendable {
    var id: ImageProviderID { get }
    var capabilities: ImageProviderCapabilities { get }

    /// Returns up to `limit` images, best first.
    ///
    /// Conformers must not return anything above `capabilities.bestFidelity`,
    /// and must not return images whose licence they can't account for, the
    /// registry double-checks both, but the honest place to enforce it is here.
    func images(for query: ImageQuery, limit: Int) async throws -> [ImageResult]
}

enum ImageProviderError: Error, Sendable {
    case notSupported
    case rateLimited(retryAfter: TimeInterval?)
    case noResults
    case transport(String)
}
