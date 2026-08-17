import Foundation

/// A geographic coordinate.
///
/// Deliberately not `CLLocationCoordinate2D`, this type crosses the network
/// boundary to and from the backend, so it needs to be `Codable` and `Sendable`
/// without conformance gymnastics. Convert at the edge if MapKit needs it.
struct Coordinate: Hashable, Codable, Sendable {
    var latitude: Double
    var longitude: Double

    init(_ latitude: Double, _ longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// What kind of thing a place is. Drives icon choice and, later, which image
/// provider is likely to have good coverage, Google Places is strong on hotels
/// and restaurants, Wikimedia is strong on landmarks and natural features.
enum PlaceKind: String, Codable, Sendable, CaseIterable {
    case region
    case city
    case neighborhood
    case lodging
    case restaurant
    case beach
    case trail
    case landmark
    case naturalFeature
    case transitHub
    case venue
    case other
}

/// A reference to a real, specific place in the world.
///
/// This is the unit an image lookup is keyed on. The whole premise of the app is
/// that a photo is evidence of a *particular* spot, so anything we might show
/// photos for (a destination, a hotel, a stretch of beach, an airport arrival)
/// resolves to one of these.
///
/// `externalIDs` is what keeps the image abstraction honest: a provider that can
/// match on a Google Place ID or a Wikidata Q-number is proving it found the
/// right place, rather than doing a text search and hoping.
struct PlaceRef: Identifiable, Hashable, Codable, Sendable {
    /// Stable identity for caching and SwiftUI. Prefer a strong external ID when
    /// we have one; fall back to a normalized name + coordinate.
    var id: String {
        if let googlePlaceID = externalIDs.googlePlaceID { return "gp:\(googlePlaceID)" }
        if let wikidataID = externalIDs.wikidataID { return "wd:\(wikidataID)" }
        if let coordinate {
            return "geo:\(name.lowercased())@\(coordinate.latitude),\(coordinate.longitude)"
        }
        return "name:\(name.lowercased())|\(country ?? "??")"
    }

    var name: String
    var kind: PlaceKind
    var locality: String?
    var adminArea: String?
    var country: String?
    var coordinate: Coordinate?
    var externalIDs: ExternalPlaceIDs

    init(
        name: String,
        kind: PlaceKind = .other,
        locality: String? = nil,
        adminArea: String? = nil,
        country: String? = nil,
        coordinate: Coordinate? = nil,
        externalIDs: ExternalPlaceIDs = .init()
    ) {
        self.name = name
        self.kind = kind
        self.locality = locality
        self.adminArea = adminArea
        self.country = country
        self.coordinate = coordinate
        self.externalIDs = externalIDs
    }

    /// "Vestrahorn, Southeast Iceland", the line under a destination title.
    var subtitle: String {
        [locality, adminArea, country]
            .compactMap { $0 }
            .removingDuplicates()
            .prefix(2)
            .joined(separator: ", ")
    }

    /// The best free-text string to hand a provider that can only do keyword
    /// search. Used as a last resort, and results from it are never better than
    /// `.representative` fidelity.
    var searchText: String {
        [name, locality, country].compactMap { $0 }.removingDuplicates().joined(separator: ", ")
    }
}

/// Identifiers assigned by outside catalogs.
///
/// Each provider looks for the ID it understands and ignores the rest, which is
/// what lets us add or drop a provider without touching call sites.
struct ExternalPlaceIDs: Hashable, Codable, Sendable {
    var googlePlaceID: String?
    var wikidataID: String?
    var openStreetMapID: String?
    /// Exact English Wikipedia article title, which is what the Wikimedia image
    /// lookup keys on. Worth carrying separately from `name` because the article
    /// is often titled differently from how anyone refers to the place.
    var wikipediaTitle: String?

    init(
        googlePlaceID: String? = nil,
        wikidataID: String? = nil,
        openStreetMapID: String? = nil,
        wikipediaTitle: String? = nil
    ) {
        self.googlePlaceID = googlePlaceID
        self.wikidataID = wikidataID
        self.openStreetMapID = openStreetMapID
        self.wikipediaTitle = wikipediaTitle
    }

    var isEmpty: Bool {
        googlePlaceID == nil && wikidataID == nil && openStreetMapID == nil && wikipediaTitle == nil
    }
}

private extension Array where Element: Hashable {
    func removingDuplicates() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
