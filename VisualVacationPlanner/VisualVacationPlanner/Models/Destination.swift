import Foundation

/// One candidate answer to "where should I go?".
///
/// Field order here mirrors the JSON we'll ask Claude for later, so the eventual
/// structured-output schema and this type stay in step.
struct Destination: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var place: PlaceRef

    /// The magazine deck, one line, specific, no adjectives that could apply to
    /// anywhere. "Black sand, no guardrails, one road in."
    var headline: String

    /// Two or three sentences of orientation.
    var summary: String

    /// Scored only on what the prompt actually asked about.
    var ratings: [CategoryRating]

    /// Photos of the destination itself. Populated by the image layer, not by
    /// the planner, the model names places, it never supplies image URLs.
    var photos: [ImageResult]

    var bestTimeToVisit: String?
    var budget: BudgetBand?

    /// The thing an itinerary leaves out. Surfaced deliberately, because the whole
    /// point is to show what would actually change your mind.
    var caveat: String?

    init(
        id: String,
        place: PlaceRef,
        headline: String,
        summary: String,
        ratings: [CategoryRating] = [],
        photos: [ImageResult] = [],
        bestTimeToVisit: String? = nil,
        budget: BudgetBand? = nil,
        caveat: String? = nil
    ) {
        self.id = id
        self.place = place
        self.headline = headline
        self.summary = summary
        self.ratings = ratings
        self.photos = photos
        self.bestTimeToVisit = bestTimeToVisit
        self.budget = budget
        self.caveat = caveat
    }

    // `photos` is filled by the image layer, so the planner never sends it, and
    // `ratings` can come back empty for an unusual prompt. Synthesized decoding
    // would reject both. (Optional properties are already lenient.)
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        place = try container.decode(PlaceRef.self, forKey: .place)
        headline = try container.decode(String.self, forKey: .headline)
        summary = try container.decode(String.self, forKey: .summary)
        ratings = try container.decodeIfPresent([CategoryRating].self, forKey: .ratings) ?? []
        photos = try container.decodeIfPresent([ImageResult].self, forKey: .photos) ?? []
        bestTimeToVisit = try container.decodeIfPresent(String.self, forKey: .bestTimeToVisit)
        budget = try container.decodeIfPresent(BudgetBand.self, forKey: .budget)
        caveat = try container.decodeIfPresent(String.self, forKey: .caveat)
    }

    var name: String { place.name }

    /// Only photos we're willing to stand behind as depicting this place.
    var evidencePhotos: [ImageResult] {
        photos.filter(\.isPresentableAsEvidence)
    }

    /// The strongest few ratings, for the compact row on the card. Full set lives
    /// on the detail screen.
    func topRatings(_ count: Int = 3) -> [CategoryRating] {
        ratings.sorted { $0.stars > $1.stars }.prefix(count).map { $0 }
    }
}

/// A rough per-person daily spend, in whole units of `currencyCode`.
///
/// A struct rather than `ClosedRange<Int>` so the JSON stays legible
/// (`{"low": 90, "high": 160}`) when Claude is producing it.
struct BudgetBand: Hashable, Codable, Sendable {
    var low: Int
    var high: Int
    var currencyCode: String = "USD"

    init(low: Int, high: Int, currencyCode: String = "USD") {
        self.low = low
        self.high = high
        self.currencyCode = currencyCode
    }

    // Defaults don't apply to synthesized decoding; currency is routinely omitted.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        low = try container.decode(Int.self, forKey: .low)
        high = try container.decode(Int.self, forKey: .high)
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) ?? "USD"
    }

    var formatted: String {
        let style = FloatingPointFormatStyle<Double>.Currency(code: currencyCode)
            .precision(.fractionLength(0))
        return "\(Double(low).formatted(style))–\(Double(high).formatted(style)) / day"
    }
}

/// What the planner returns for one prompt: the options, plus the categories it
/// decided the prompt cared about.
struct DestinationOptions: Hashable, Codable, Sendable {
    /// Drives which ratings appear, and in what order, on the detail screen.
    var categories: [RatingCategory]

    var destinations: [Destination]
}
