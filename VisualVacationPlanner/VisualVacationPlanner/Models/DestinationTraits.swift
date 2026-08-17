import Foundation

/// Structured facts about a destination that a prompt can be matched against.
///
/// Separate from `Destination` on purpose. `Destination` is the shape the
/// planner returns and the UI renders; this is selection machinery. A prompt
/// says "warm, walkable, cheap", and something has to turn that into a ranking
/// over real places. Ratings alone can't: a five star weather score doesn't say
/// whether the weather is hot or cold, and "cheap" is a direction, not a rating.
struct DestinationTraits: Hashable, Sendable {
    var climate: Climate
    var terrain: Set<Terrain>
    var region: Region
    /// 1 quiet, 5 heaving. Used when someone explicitly asks to avoid crowds.
    var crowding: Int
    /// How long the place actually justifies, used to nudge ranking when a
    /// prompt names a trip length.
    var idealDays: ClosedRange<Int>

    enum Climate: String, Hashable, Sendable, CaseIterable {
        case cold, temperate, warm, tropical

        /// Distance between two climates, so "warm" still ranks temperate above
        /// cold rather than treating everything that isn't an exact match as
        /// equally wrong.
        func distance(to other: Climate) -> Int {
            let order = Climate.allCases
            let a = order.firstIndex(of: self) ?? 0
            let b = order.firstIndex(of: other) ?? 0
            return abs(a - b)
        }
    }

    enum Terrain: String, Hashable, Sendable, CaseIterable {
        case coast, beaches, mountains, forest, desert, city, islands, lakes, volcanic, countryside
    }

    enum Region: String, Hashable, Sendable, CaseIterable {
        case northernEurope, southernEurope, easternEurope, centralEurope
        case northAmerica, latinAmerica, asia, africa, oceania, middleEast

        var label: String {
            switch self {
            case .northernEurope: "Northern Europe"
            case .southernEurope: "Southern Europe"
            case .easternEurope: "Eastern Europe"
            case .centralEurope: "Central Europe"
            case .northAmerica: "North America"
            case .latinAmerica: "Latin America"
            case .asia: "Asia"
            case .africa: "Africa"
            case .oceania: "Oceania"
            case .middleEast: "Middle East"
            }
        }
    }
}

/// What we managed to read out of the free-text prompt.
///
/// Every field is optional or empty-able, because a prompt like "somewhere nice"
/// legitimately says almost nothing and the planner still has to answer.
struct TripCriteria: Hashable, Sendable {
    /// What to score destinations on, most important first.
    var categories: [RatingCategory] = []
    var climate: DestinationTraits.Climate?
    var terrain: Set<DestinationTraits.Terrain> = []
    var regions: Set<DestinationTraits.Region> = []
    var maxDailyBudgetUSD: Int?
    var durationDays: Int?
    var avoidsCrowds = false
    /// Places the prompt named outright, matched against catalog names.
    var namedPlaces: [String] = []

    var isEmpty: Bool {
        categories.isEmpty && climate == nil && terrain.isEmpty && regions.isEmpty
            && maxDailyBudgetUSD == nil && !avoidsCrowds && namedPlaces.isEmpty
    }
}
