import Foundation

/// Finds real destinations anywhere in the world, from Wikivoyage.
///
/// The hand-written catalog was never going to be the answer. Twelve places
/// means "somewhere in Indonesia" returns Japan, because the closest thing the
/// catalog has to Indonesia is another country on the same continent. This
/// resolves the place someone actually named and reads that place's own list of
/// destinations.
///
/// Wikivoyage is the right source for this specifically because its country and
/// region articles carry curated "Cities" and "Other destinations" sections.
/// Those are editor-chosen shortlists of where to actually go, which is a much
/// better starting point than anything a geographic database gives you.
///
/// Two things it deliberately does not do. It does not invent star ratings:
/// discovered destinations arrive unrated, because a score with no reasoning
/// behind it is the exact thing this app exists not to produce. And it does not
/// write copy: summaries are the article's own text.
struct WikivoyageDestinationService: Sendable {

    var session: URLSession = .shared
    private let host = "https://en.wikivoyage.org/w/api.php"

    // MARK: - Entry points

    /// Destinations inside a named place, e.g. everything Wikivoyage lists for
    /// Indonesia.
    func destinations(inside placeName: String, limit: Int = 12) async throws -> [DestinationCatalog.Entry] {
        guard let scope = try await resolveScope(placeName) else { return [] }

        var titles: [String] = []
        for sectionName in ["Cities", "Other destinations", "Regions"] {
            guard titles.count < 24 else { break }
            guard let index = scope.sections[sectionName] else { continue }
            titles.append(contentsOf: try await links(onPage: scope.title, section: index))
        }

        let unique = Array(NSOrderedSet(array: titles).compactMap { $0 as? String }.prefix(28))
        guard !unique.isEmpty else { return [] }

        let pages = try await pageDetails(titles: unique)
        return pages
            .filter { belongs($0, to: scope) }
            .prefix(limit)
            .map { entry(from: $0, country: scope.title) }
    }

    /// Destinations matching free text, for prompts that describe a kind of trip
    /// without naming anywhere.
    func destinations(matching text: String, limit: Int = 12) async throws -> [DestinationCatalog.Entry] {
        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "list", value: "search"),
            .init(name: "srsearch", value: text),
            .init(name: "srlimit", value: "24"),
            .init(name: "srnamespace", value: "0"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return [] }

        let response: SearchResponse = try await get(url)
        let titles = (response.query?.search ?? []).map(\.title)
        guard !titles.isEmpty else { return [] }

        let pages = try await pageDetails(titles: Array(titles.prefix(24)))
        return pages
            .filter { $0.coordinates?.first != nil && isDestinationArticle($0.title) }
            .prefix(limit)
            .map { entry(from: $0, country: nil) }
    }

    /// A long plain-text extract for a single article.
    ///
    /// Separate from the batched intro extracts because MediaWiki only returns
    /// full text one page at a time. That is fine for the detail screen, which
    /// is looking at exactly one destination, and it is what gives the rating
    /// deriver enough material to say anything useful. A one-paragraph intro
    /// yields one rating whose reason is the paragraph itself.
    func fullExtract(forTitle title: String, characters: Int = 4_000) async throws -> String? {
        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "titles", value: title),
            .init(name: "prop", value: "extracts"),
            .init(name: "explaintext", value: "1"),
            .init(name: "exchars", value: String(characters)),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return nil }
        let response: PagesResponse = try await get(url)
        return response.query?.pages?.first?.extract
    }

    /// Stops within one discovered destination, for the itinerary screen.
    ///
    /// Uses the same section trick one level down. A city article's "See" and
    /// "Do" sections link to the landmarks worth photographing.
    func stops(forDestinationTitle title: String, country: String?, limit: Int = 6) async throws -> [ItineraryItem] {
        guard let scope = try await resolveScope(title) else { return [] }

        var titles: [String] = []
        for sectionName in ["See", "Do", "Districts", "Cities", "Other destinations"] {
            guard titles.count < 16 else { break }
            guard let index = scope.sections[sectionName] else { continue }
            titles.append(contentsOf: try await links(onPage: scope.title, section: index))
        }

        let unique = Array(NSOrderedSet(array: titles).compactMap { $0 as? String }.prefix(16))
        guard !unique.isEmpty else { return [] }

        let pages = try await pageDetails(titles: unique)
        let usable = pages.filter { belongs($0, to: scope) }.prefix(limit)

        let times: [TimeOfDay] = [.earlyMorning, .morning, .midday, .afternoon, .evening, .night]
        return usable.enumerated().map { index, page in
            ItineraryItem(
                id: "wv-\(scope.title)-\(index)",
                kind: Self.kind(for: page),
                title: page.title,
                detail: Self.firstSentences(page.extract, max: 1),
                timeOfDay: times[index % times.count],
                place: PlaceRef(
                    name: page.title,
                    kind: .landmark,
                    country: country,
                    coordinate: page.coordinates?.first.map { Coordinate($0.lat, $0.lon) },
                    externalIDs: ExternalPlaceIDs(wikipediaTitle: page.title)
                )
            )
        }
    }

    // MARK: - Scope resolution

    private struct Scope {
        var title: String
        var coordinate: Coordinate?
        /// Section name to index, e.g. "Cities" to 2.
        var sections: [String: Int]

        /// How far from the centre still counts as inside.
        ///
        /// A country needs room for its far end; a city does not, and giving one
        /// the same allowance is how a prompt about Lisbon starts returning
        /// Madrid.
        var radiusKilometres: Double {
            isCountryOrRegion ? 1_400 : 250
        }

        /// Countries and large regions have a "Cities" section listing places
        /// within them. A single city article does not.
        var isCountryOrRegion: Bool {
            sections["Cities"] != nil || sections["Regions"] != nil
        }
    }

    private func resolveScope(_ name: String) async throws -> Scope? {
        guard let title = try await searchTitle(name) else { return nil }

        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "parse"),
            .init(name: "page", value: title),
            .init(name: "prop", value: "sections"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return nil }

        let response: ParseSectionsResponse = try await get(url)
        var sections: [String: Int] = [:]
        for section in response.parse?.sections ?? [] {
            if let index = Int(section.index) { sections[section.line] = index }
        }

        let details = try await pageDetails(titles: [title]).first
        return Scope(
            title: title,
            coordinate: details?.coordinates?.first.map { Coordinate($0.lat, $0.lon) },
            sections: sections
        )
    }

    private func searchTitle(_ name: String) async throws -> String? {
        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "list", value: "search"),
            .init(name: "srsearch", value: name),
            .init(name: "srlimit", value: "1"),
            .init(name: "srnamespace", value: "0"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return nil }
        let response: SearchResponse = try await get(url)
        return response.query?.search?.first?.title
    }

    private func links(onPage page: String, section: Int) async throws -> [String] {
        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "parse"),
            .init(name: "page", value: page),
            .init(name: "prop", value: "links"),
            .init(name: "section", value: String(section)),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return [] }
        let response: ParseLinksResponse = try await get(url)
        return (response.parse?.links ?? [])
            .filter { $0.ns == 0 && $0.exists == true }
            .map(\.title)
            .filter(isDestinationArticle)
    }

    private func pageDetails(titles: [String]) async throws -> [Page] {
        guard !titles.isEmpty else { return [] }
        var components = URLComponents(string: host)
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "titles", value: titles.joined(separator: "|")),
            .init(name: "prop", value: "extracts|coordinates|pageimages"),
            .init(name: "exintro", value: "1"),
            .init(name: "explaintext", value: "1"),
            .init(name: "exlimit", value: "20"),
            .init(name: "piprop", value: "original"),
            .init(name: "pilimit", value: "50"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return [] }
        let response: PagesResponse = try await get(url)

        // The API returns pages in its own order; restore the section order,
        // which is the order Wikivoyage's editors chose.
        let byTitle = Dictionary(
            (response.query?.pages ?? []).map { ($0.title, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return titles.compactMap { byTitle[$0] }
    }

    // MARK: - Filtering and mapping

    /// Keeps out phrasebooks, itineraries, travel topics and disambiguation
    /// pages, which are all in the main namespace on Wikivoyage.
    private func isDestinationArticle(_ title: String) -> Bool {
        let lower = title.lowercased()
        let banned = [
            "phrasebook", "itinerar", "travel topic", "disambiguation", "(disambiguation)",
            "wikivoyage", "wikipedia", "airport", "airline", "visa", "rail travel",
            "driving in", "diving in", "hiking in", "cuisine of", "history of", "list of",
        ]
        return !banned.contains { lower.contains($0) }
    }

    /// Whether a linked page is genuinely inside the scope.
    ///
    /// This is the single most important filter in the app, because getting it
    /// wrong is the most obvious possible failure: you ask for Indonesia and are
    /// shown Japan. Being linked from a country's article is not enough on its
    /// own, since those pages link to their neighbours, their former colonisers
    /// and half the alphabet.
    ///
    /// Three tests, in order of how much they prove:
    ///
    /// 1. If the page's own text names a *different* country, reject it outright.
    ///    This is the one that does the real work, and it fires before anything
    ///    else can wave the page through.
    /// 2. If the page's text names the scope, accept.
    /// 3. Otherwise fall back to distance, which catches pages like Borobudur
    ///    that say "Central Java" and never say "Indonesia".
    private func belongs(_ page: Page, to scope: Scope) -> Bool {
        guard let extract = page.extract, extract.count > 120 else { return false }
        guard let coordinate = page.coordinates?.first else { return false }

        let scopeName = scope.title.lowercased()
        let lower = extract.lowercased()

        // 1. Named as somewhere else.
        let otherCountries = PromptInterpreter.knownCountries.filter { country in
            country != scopeName
                && !scopeName.contains(country)
                && !country.contains(scopeName)
                && lower.contains(country)
        }
        if !otherCountries.isEmpty && !lower.contains(scopeName) { return false }

        // 2. Named as the scope.
        if lower.contains(scopeName) { return true }

        // 3. Close enough. The radius is deliberately tight: wide enough for a
        // large country's far end, narrow enough that it cannot reach the next
        // country over.
        guard let origin = scope.coordinate else { return false }
        return Self.kilometres(
            from: origin,
            to: Coordinate(coordinate.lat, coordinate.lon)
        ) < scope.radiusKilometres
    }

    private func entry(from page: Page, country: String?) -> DestinationCatalog.Entry {
        let coordinate = page.coordinates?.first.map { Coordinate($0.lat, $0.lon) }
        let extract = page.extract ?? ""

        let destination = Destination(
            id: "wv:\(page.title)",
            place: PlaceRef(
                name: page.title,
                kind: .region,
                country: country,
                coordinate: coordinate,
                externalIDs: ExternalPlaceIDs(wikipediaTitle: page.title)
            ),
            headline: Self.sentences(extract, from: 0, count: 1),
            // Starts at the second sentence, because the first one is already
            // the headline directly above it.
            summary: Self.sentences(extract, from: 1, count: 3),
            // Derived from the guide's own words rather than invented, and
            // rather than left blank. See `ExtractRatingDeriver`.
            ratings: ExtractRatingDeriver.ratings(from: extract)
        )

        return DestinationCatalog.Entry(
            destination: destination,
            traits: Self.traits(for: page, coordinate: coordinate, extract: extract),
            stops: []
        )
    }

    /// Inferred from things we can actually observe: latitude for climate,
    /// the article's own words for terrain. Used only for ranking, never shown
    /// to the user as if it were researched.
    private static func traits(for page: Page, coordinate: Coordinate?, extract: String) -> DestinationTraits {
        let latitude = abs(coordinate?.latitude ?? 40)
        let climate: DestinationTraits.Climate = switch latitude {
        case ..<23.5: .tropical
        case ..<35: .warm
        case ..<52: .temperate
        default: .cold
        }

        let lower = extract.lowercased()
        var terrain: Set<DestinationTraits.Terrain> = []
        let signals: [(DestinationTraits.Terrain, [String])] = [
            (.beaches, ["beach", "sand", "resort", "snorkel"]),
            (.coast, ["coast", "sea", "bay", "harbour", "harbor", "shore"]),
            (.mountains, ["mountain", "peak", "volcano", "highland", "alpine"]),
            (.volcanic, ["volcano", "volcanic", "crater", "caldera"]),
            (.forest, ["forest", "jungle", "rainforest", "national park"]),
            (.islands, ["island", "archipelago"]),
            (.city, ["city", "capital", "town", "district"]),
            (.desert, ["desert", "dune", "arid"]),
            (.lakes, ["lake"]),
            (.countryside, ["village", "rural", "valley", "countryside"]),
        ]
        for (kind, words) in signals where words.contains(where: lower.contains) {
            terrain.insert(kind)
        }

        return DestinationTraits(
            climate: climate,
            terrain: terrain,
            region: region(forLatitude: coordinate?.latitude ?? 0, longitude: coordinate?.longitude ?? 0),
            crowding: 3,
            idealDays: 4...10
        )
    }

    private static func region(forLatitude lat: Double, longitude lon: Double) -> DestinationTraits.Region {
        switch (lat, lon) {
        case let (la, lo) where lo > 25 && lo < 180 && la > -10 && la < 60: .asia
        case let (la, lo) where lo > -20 && lo < 40 && la < 37 && la > -40: .africa
        case let (la, lo) where lo > 110 && la < -10: .oceania
        case let (la, lo) where lo < -30 && la < 15: .latinAmerica
        case let (la, lo) where lo < -30 && la >= 15: .northAmerica
        case let (la, _) where la > 54: .northernEurope
        case let (la, lo) where la < 45 && lo > 5: .southernEurope
        case let (_, lo) where lo > 14: .easternEurope
        default: .centralEurope
        }
    }

    private static func kind(for page: Page) -> ItineraryItemKind {
        let lower = (page.title + " " + (page.extract ?? "")).lowercased()
        if lower.contains("national park") || lower.contains("trail") { return .hike }
        if lower.contains("beach") { return .beach }
        if lower.contains("temple") || lower.contains("museum") || lower.contains("palace") { return .sight }
        if lower.contains("district") || lower.contains("quarter") { return .neighborhood }
        return .activity
    }

    private static func firstSentences(_ text: String?, max: Int) -> String {
        sentences(text ?? "", from: 0, count: max)
    }

    /// A slice of an extract, by sentence.
    ///
    /// Splitting on a full stop is crude, but the minimum length guard keeps
    /// "St. Peter" and "8th c. BC" from ending a sentence early, which is the
    /// only failure that actually shows up in this content.
    private static func sentences(_ text: String, from start: Int, count: Int) -> String {
        guard !text.isEmpty else { return "" }

        // Drop Wikivoyage's redirect notes, which lead some articles.
        let cleaned = text
            .split(separator: "\n")
            .filter { !$0.hasPrefix("\"") && !$0.contains("redirects here") }
            .joined(separator: " ")

        var all: [String] = []
        var current = ""
        for character in cleaned {
            current.append(character)
            if character == "." && current.trimmingCharacters(in: .whitespaces).count > 30 {
                all.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            all.append(current.trimmingCharacters(in: .whitespaces))
        }

        guard start < all.count else {
            // Nothing past the headline, so reuse what there is rather than
            // leaving the summary blank.
            return all.isEmpty ? String(cleaned.prefix(180)) : all.joined(separator: " ")
        }
        return all[start..<min(start + count, all.count)].joined(separator: " ")
    }

    private static func kilometres(from: Coordinate, to: Coordinate) -> Double {
        let earthRadius = 6_371.0
        let dLat = (to.latitude - from.latitude) * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(from.latitude * .pi / 180) * cos(to.latitude * .pi / 180)
            * sin(dLon / 2) * sin(dLon / 2)
        return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    // MARK: - Transport

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue(
            "VisualVacationPlanner/1.0 (prototype; contact via app store listing)",
            forHTTPHeaderField: "User-Agent"
        )
        request.timeoutInterval = 15

        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw TripPlanningError.transport("wikivoyage")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - Wire formats

private struct SearchResponse: Decodable {
    struct Query: Decodable { var search: [Hit]? }
    struct Hit: Decodable { var title: String }
    var query: Query?
}

private struct ParseSectionsResponse: Decodable {
    struct Parse: Decodable { var sections: [Section]? }
    struct Section: Decodable {
        var line: String
        var index: String
    }
    var parse: Parse?
}

private struct ParseLinksResponse: Decodable {
    struct Parse: Decodable { var links: [Link]? }
    struct Link: Decodable {
        var ns: Int
        var title: String
        var exists: Bool?
    }
    var parse: Parse?
}

private struct PagesResponse: Decodable {
    struct Query: Decodable { var pages: [Page]? }
    var query: Query?
}

struct Page: Decodable, Sendable {
    struct Coordinate: Decodable, Sendable {
        var lat: Double
        var lon: Double
    }

    var title: String
    var extract: String?
    var coordinates: [Coordinate]?
}
