import Foundation

/// Which upstream service an image came from.
///
/// A `String` raw value rather than a closed enum so the backend can introduce a
/// provider without shipping a client update; unknown values decode to
/// `.unknown` and are still displayable, just without a nice display name.
struct ImageProviderID: Hashable, Sendable, RawRepresentable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(_ rawValue: String) { self.rawValue = rawValue }

    static let googlePlaces = ImageProviderID("google_places")
    static let wikimedia = ImageProviderID("wikimedia_commons")
    static let flickr = ImageProviderID("flickr")
    static let unsplash = ImageProviderID("unsplash")
    static let sample = ImageProviderID("sample")
    static let unknown = ImageProviderID("unknown")

    var displayName: String {
        switch rawValue {
        case ImageProviderID.googlePlaces.rawValue: "Google"
        case ImageProviderID.wikimedia.rawValue: "Wikimedia Commons"
        case ImageProviderID.flickr.rawValue: "Flickr"
        case ImageProviderID.unsplash.rawValue: "Unsplash"
        case ImageProviderID.sample.rawValue: "Sample data"
        default: rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

// Encoded as a bare string rather than `{"rawValue": …}`, so the JSON contract
// with the backend stays readable.
extension ImageProviderID: Codable {
    init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// How confident we are that this photo actually depicts the place that was
/// asked for.
///
/// This is the single most important field on `ImageResult`. The app's promise is
/// that you are looking at the real spot, so a photo that is merely *evocative*
/// of the region must never be presentable as evidence of it. `Comparable`, so
/// callers can set a floor and the registry can enforce it.
enum SubjectFidelity: String, Codable, Sendable, CaseIterable, Comparable {
    /// Provider tied this photo to the exact entity, a Google Place ID, a
    /// Wikidata item. This is the bar we want for hotels, beaches, landmarks.
    case exact

    /// Geotagged within a short distance of the target. Right spot, probably not
    /// the exact framing, "the trail", not "that switchback".
    case nearby

    /// Correct subject and region by text match, but nothing proves it is this
    /// specific place. Usable with a visible caveat.
    case representative

    /// Pretty travel imagery with no claim to any location. Legal for ambience
    /// behind the prompt field; never legitimate on a destination card.
    case decorative

    private var rank: Int {
        switch self {
        case .exact: 3
        case .nearby: 2
        case .representative: 1
        case .decorative: 0
        }
    }

    static func < (lhs: SubjectFidelity, rhs: SubjectFidelity) -> Bool {
        lhs.rank < rhs.rank
    }

    /// Shown as a chip on the photo when we can't claim `.exact`, so the user is
    /// never misled about what they're looking at.
    var caveat: String? {
        switch self {
        case .exact: nil
        case .nearby: "Nearby"
        case .representative: "Not verified"
        case .decorative: "Illustrative"
        }
    }
}

/// Terms under which a photo may be shown.
///
/// Not cosmetic. Flickr results are only usable if we filter to CC licenses, and
/// Google Places imagery carries display obligations of its own. Encoding the
/// license in the model means the UI can't accidentally show something it isn't
/// allowed to, and `requiresVisibleCredit` drives the attribution overlay.
enum PhotoLicense: Hashable, Codable, Sendable {
    case publicDomain
    case creativeCommons(CreativeCommons)
    /// Usable only under the provider's own terms of service, which typically
    /// require a specific badge or link (e.g. Google Places photos).
    case providerTerms(name: String)
    case unknown

    struct CreativeCommons: Hashable, Codable, Sendable {
        var code: String       // "CC BY-SA 4.0"
        var url: URL?
        var requiresAttribution: Bool = true
        var allowsCommercialUse: Bool = true

        init(
            code: String,
            url: URL? = nil,
            requiresAttribution: Bool = true,
            allowsCommercialUse: Bool = true
        ) {
            self.code = code
            self.url = url
            self.requiresAttribution = requiresAttribution
            self.allowsCommercialUse = allowsCommercialUse
        }

        // Defaults don't apply to synthesized decoding. Both flags default to
        // the conservative reading: assume attribution is required.
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            code = try container.decode(String.self, forKey: .code)
            url = try container.decodeIfPresent(URL.self, forKey: .url)
            requiresAttribution = try container.decodeIfPresent(Bool.self, forKey: .requiresAttribution) ?? true
            allowsCommercialUse = try container.decodeIfPresent(Bool.self, forKey: .allowsCommercialUse) ?? true
        }
    }

    var shortName: String {
        switch self {
        case .publicDomain: "Public domain"
        case .creativeCommons(let cc): cc.code
        case .providerTerms(let name): "\(name) terms"
        case .unknown: "Unknown licence"
        }
    }

    var requiresVisibleCredit: Bool {
        switch self {
        case .publicDomain: false
        case .creativeCommons(let cc): cc.requiresAttribution
        case .providerTerms: true
        case .unknown: true
        }
    }

    var isCreativeCommons: Bool {
        if case .creativeCommons = self { return true }
        return false
    }

    /// A conservative gate: anything we can't positively account for stays out of
    /// the app rather than being shown and apologised for later.
    var isSafeToDisplay: Bool {
        switch self {
        case .publicDomain, .creativeCommons, .providerTerms: true
        case .unknown: false
        }
    }
}

/// Who made the photo and where it came from.
struct Attribution: Hashable, Codable, Sendable {
    var authorName: String? = nil
    var authorURL: URL? = nil
    /// Human-readable source, e.g. "Wikimedia Commons".
    var sourceName: String
    /// Link back to the original, required by most CC licences.
    var sourceURL: URL? = nil
    var license: PhotoLicense

    /// The one-line credit rendered over the photo.
    var creditLine: String {
        switch (authorName, license) {
        case (let author?, .publicDomain):
            "\(author) · Public domain"
        case (let author?, _):
            "\(author) · \(sourceName)"
        case (nil, _):
            sourceName
        }
    }

    static func sample(_ author: String) -> Attribution {
        Attribution(
            authorName: author,
            sourceName: "Sample data",
            license: .creativeCommons(.init(code: "CC BY 4.0"))
        )
    }
}

/// One photo, with everything needed to display it *and* credit it correctly.
///
/// `remoteURL` is optional on purpose. Until a real provider is wired up we run
/// on sample data with no URLs at all, and the view falls back to the gradient
/// derived from `placeholderSeed`. That gradient is not throwaway scaffolding:
/// it is the same loading state a real image shows before it decodes, so the
/// sample-data build exercises the production render path.
struct ImageResult: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var providerID: ImageProviderID
    /// Full-resolution image. `nil` when running on sample data.
    var remoteURL: URL?
    /// Smaller variant for grids and carousels, when the provider offers one.
    var thumbnailURL: URL?
    /// Width ÷ height. Drives the varied, non-uniform photo grid.
    var aspectRatio: Double
    /// Short description, used for VoiceOver.
    var altText: String
    /// The real, human-written description of what this photograph shows, when
    /// the source has one. Shown when someone taps a photo, so the answer to
    /// "what am I actually looking at" comes from whoever took it rather than
    /// from us guessing.
    var caption: String?
    var attribution: Attribution
    var fidelity: SubjectFidelity
    /// Stable input to the placeholder gradient, so a given photo always fades in
    /// from the same colour instead of flickering between renders.
    var placeholderSeed: Int

    init(
        id: String,
        providerID: ImageProviderID,
        remoteURL: URL? = nil,
        thumbnailURL: URL? = nil,
        aspectRatio: Double = 1.5,
        altText: String,
        caption: String? = nil,
        attribution: Attribution,
        fidelity: SubjectFidelity,
        placeholderSeed: Int? = nil
    ) {
        self.id = id
        self.providerID = providerID
        self.remoteURL = remoteURL
        self.thumbnailURL = thumbnailURL
        self.aspectRatio = aspectRatio
        self.altText = altText
        self.caption = caption
        self.attribution = attribution
        self.fidelity = fidelity
        self.placeholderSeed = placeholderSeed ?? Self.stableSeed(from: id)
    }

    // Provider adapters routinely can't report an aspect ratio, and the seed is
    // always derivable from the id, so neither is required on the wire.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        self.id = id
        providerID = try container.decodeIfPresent(ImageProviderID.self, forKey: .providerID) ?? .unknown
        remoteURL = try container.decodeIfPresent(URL.self, forKey: .remoteURL)
        thumbnailURL = try container.decodeIfPresent(URL.self, forKey: .thumbnailURL)
        aspectRatio = try container.decodeIfPresent(Double.self, forKey: .aspectRatio) ?? 1.5
        altText = try container.decodeIfPresent(String.self, forKey: .altText) ?? ""
        caption = try container.decodeIfPresent(String.self, forKey: .caption)
        attribution = try container.decode(Attribution.self, forKey: .attribution)
        fidelity = try container.decodeIfPresent(SubjectFidelity.self, forKey: .fidelity) ?? .representative
        placeholderSeed = try container.decodeIfPresent(Int.self, forKey: .placeholderSeed)
            ?? Self.stableSeed(from: id)
    }

    /// `hashValue` is not stable across launches, so derive the seed ourselves.
    static func stableSeed(from string: String) -> Int {
        var hash = 5381
        for byte in string.utf8 {
            hash = (hash &* 33) &+ Int(byte)
        }
        return abs(hash)
    }

    /// Whether this image may be presented as evidence of a real place.
    var isPresentableAsEvidence: Bool {
        fidelity > .decorative && attribution.license.isSafeToDisplay
    }
}
