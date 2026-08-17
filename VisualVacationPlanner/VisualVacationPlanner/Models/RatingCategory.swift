import Foundation

/// A dimension a destination gets scored on, hiking, cost, nightlife, and so on.
///
/// Modelled as a string-backed struct rather than a closed enum because the
/// categories are *derived from the user's prompt*. Someone who asks about
/// "diving with kids in shoulder season" should get scored on diving, not on the
/// nearest thing in a hardcoded list. A category we've never seen still decodes,
/// still renders, and just falls back to a generic icon.
struct RatingCategory: Hashable, Sendable, RawRepresentable, Identifiable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = Self.normalize(rawValue)
    }

    init(_ rawValue: String) {
        self.init(rawValue: rawValue)
    }

    var id: String { rawValue }

    private static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "-", with: "_")
    }

    // The common set. Not exhaustive, see the note above.
    static let hiking = RatingCategory("hiking")
    static let weather = RatingCategory("weather")
    static let cost = RatingCategory("cost")
    static let nightlife = RatingCategory("nightlife")
    static let food = RatingCategory("food")
    static let accessibility = RatingCategory("accessibility")
    static let culture = RatingCategory("culture")
    static let beaches = RatingCategory("beaches")
    static let crowds = RatingCategory("crowds")
    static let nature = RatingCategory("nature")
    static let walkability = RatingCategory("walkability")
    static let familyFriendly = RatingCategory("family_friendly")
    static let solitude = RatingCategory("solitude")
    static let wellness = RatingCategory("wellness")
    static let diving = RatingCategory("diving")
    static let skiing = RatingCategory("skiing")
    static let mountains = RatingCategory("mountains")

    static let known: [RatingCategory] = [
        .hiking, .weather, .cost, .nightlife, .food, .accessibility, .culture,
        .beaches, .crowds, .nature, .walkability, .familyFriendly, .solitude,
        .wellness, .diving, .skiing, .mountains,
    ]

    var label: String {
        switch rawValue {
        case RatingCategory.familyFriendly.rawValue: "Family"
        case RatingCategory.cost.rawValue: "Value"
        default:
            rawValue
                .split(separator: "_")
                .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                .joined(separator: " ")
        }
    }

    var systemImageName: String {
        switch rawValue {
        case RatingCategory.hiking.rawValue: "figure.hiking"
        case RatingCategory.weather.rawValue: "sun.max"
        case RatingCategory.cost.rawValue: "dollarsign.circle"
        case RatingCategory.nightlife.rawValue: "moon.stars"
        case RatingCategory.food.rawValue: "fork.knife"
        case RatingCategory.accessibility.rawValue: "figure.roll"
        case RatingCategory.culture.rawValue: "building.columns"
        case RatingCategory.beaches.rawValue: "beach.umbrella"
        case RatingCategory.crowds.rawValue: "person.3"
        case RatingCategory.nature.rawValue: "leaf"
        case RatingCategory.walkability.rawValue: "figure.walk"
        case RatingCategory.familyFriendly.rawValue: "figure.2.and.child.holdinghands"
        case RatingCategory.solitude.rawValue: "mountain.2"
        case RatingCategory.wellness.rawValue: "drop"
        case RatingCategory.diving.rawValue: "water.waves"
        case RatingCategory.skiing.rawValue: "figure.skiing.downhill"
        case RatingCategory.mountains.rawValue: "mountain.2"
        default: "star"
        }
    }
}

extension RatingCategory: Codable {
    init(from decoder: Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// A score on one category, plus the sentence that justifies it.
///
/// The reason is not optional. A bare "Hiking: 4/5" is exactly the frictionless,
/// unfalsifiable output this app exists to push back on, the reason is where a
/// rating either earns trust or gives itself away.
struct CategoryRating: Identifiable, Hashable, Codable, Sendable {
    var category: RatingCategory
    /// 1–5, halves allowed. Clamped on init so bad model output can't break the
    /// star row.
    var stars: Double
    var reason: String

    var id: String { category.rawValue }

    init(category: RatingCategory, stars: Double, reason: String) {
        let rounded = (stars * 2).rounded() / 2
        self.category = category
        self.stars = min(5, max(1, rounded))
        self.reason = reason
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            category: try container.decode(RatingCategory.self, forKey: .category),
            stars: try container.decode(Double.self, forKey: .stars),
            reason: try container.decode(String.self, forKey: .reason)
        )
    }
}
