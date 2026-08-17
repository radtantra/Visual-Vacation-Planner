import Foundation

/// What sort of moment an itinerary entry is.
///
/// Two jobs: pick an icon, and tell the image layer what it's looking for.
/// "Arriving at Keflavík" and "dinner at Dill" want very different photo
/// searches, and `preferredPlaceKind` is the hint that carries that across.
enum ItineraryItemKind: String, Codable, Sendable, CaseIterable {
    case transit
    case lodging
    case meal
    case hike
    case beach
    case sight
    case neighborhood
    case activity
    case nightlife
    case rest

    var systemImageName: String {
        switch self {
        case .transit: "airplane"
        case .lodging: "bed.double"
        case .meal: "fork.knife"
        case .hike: "figure.hiking"
        case .beach: "beach.umbrella"
        case .sight: "camera"
        case .neighborhood: "building.2"
        case .activity: "figure.wave"
        case .nightlife: "moon.stars"
        case .rest: "cup.and.saucer"
        }
    }

    var preferredPlaceKind: PlaceKind {
        switch self {
        case .transit: .transitHub
        case .lodging: .lodging
        case .meal: .restaurant
        case .hike: .trail
        case .beach: .beach
        case .sight: .landmark
        case .neighborhood: .neighborhood
        case .activity, .nightlife: .venue
        case .rest: .other
        }
    }
}

enum TimeOfDay: String, Codable, Sendable, CaseIterable, Comparable {
    case earlyMorning
    case morning
    case midday
    case afternoon
    case evening
    case night

    var label: String {
        switch self {
        case .earlyMorning: "Early"
        case .morning: "Morning"
        case .midday: "Midday"
        case .afternoon: "Afternoon"
        case .evening: "Evening"
        case .night: "Night"
        }
    }

    private var order: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }

    static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.order < rhs.order
    }
}

/// A single beat of a trip, one hotel, one hike, one dinner, one arrival.
///
/// This is the tap target for the deep-dive photo grid (screen 5), which is why
/// `place` matters more than it looks: without a resolvable `PlaceRef` there is
/// nothing specific to fetch photos *of*, and the item degrades to text. The
/// planner should be pushed hard to name real, findable places.
struct ItineraryItem: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var kind: ItineraryItemKind
    var title: String
    var detail: String
    var timeOfDay: TimeOfDay?
    var durationMinutes: Int?

    /// The real-world subject of this item. `nil` for genuinely place-less beats
    /// ("slow morning, no plans").
    var place: PlaceRef?

    /// Filled lazily when the user opens the deep dive, not up front, resolving
    /// photos for every item in a seven-day trip on load would be wasteful and
    /// rate-limit us for no reason.
    var photos: [ImageResult] = []

    var supportsPhotoDeepDive: Bool { place != nil }

    // Synthesized decoding ignores property defaults and demands every key, so
    // the planner, which never sends `photos`, would fail to decode. Anything
    // with a default is decoded leniently here for that reason.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        kind = try container.decode(ItineraryItemKind.self, forKey: .kind)
        title = try container.decode(String.self, forKey: .title)
        detail = try container.decode(String.self, forKey: .detail)
        timeOfDay = try container.decodeIfPresent(TimeOfDay.self, forKey: .timeOfDay)
        durationMinutes = try container.decodeIfPresent(Int.self, forKey: .durationMinutes)
        place = try container.decodeIfPresent(PlaceRef.self, forKey: .place)
        photos = try container.decodeIfPresent([ImageResult].self, forKey: .photos) ?? []
    }

    init(
        id: String,
        kind: ItineraryItemKind,
        title: String,
        detail: String,
        timeOfDay: TimeOfDay? = nil,
        durationMinutes: Int? = nil,
        place: PlaceRef? = nil,
        photos: [ImageResult] = []
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.timeOfDay = timeOfDay
        self.durationMinutes = durationMinutes
        self.place = place
        self.photos = photos
    }
}

/// One day of a trip.
struct ItineraryDay: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var dayNumber: Int
    /// A short editorial title, "Cliffs, then the long way back".
    var title: String
    var items: [ItineraryItem]
}

/// A full day-by-day plan for one destination.
struct Itinerary: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var destinationID: String
    var days: [ItineraryDay]
    /// Practical notes that don't belong to any one day, permits, car rental,
    /// the fact that the road closes in October.
    var notes: [String] = []

    var allItems: [ItineraryItem] { days.flatMap(\.items) }

    init(id: String, destinationID: String, days: [ItineraryDay], notes: [String] = []) {
        self.id = id
        self.destinationID = destinationID
        self.days = days
        self.notes = notes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        destinationID = try container.decode(String.self, forKey: .destinationID)
        days = try container.decode([ItineraryDay].self, forKey: .days)
        notes = try container.decodeIfPresent([String].self, forKey: .notes) ?? []
    }
}
