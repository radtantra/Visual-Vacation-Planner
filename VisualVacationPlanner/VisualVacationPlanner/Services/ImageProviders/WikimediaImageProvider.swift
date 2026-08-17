import Foundation

/// Real photographs, from Wikimedia Commons by way of the Wikipedia REST API.
///
/// Two calls per place:
///
/// 1. `/api/rest_v1/page/media-list/{title}` gives every image used on an
///    article, flagged with `leadImage`, and often a real human-written caption.
/// 2. `api.php?prop=imageinfo&iiprop=extmetadata|dimensions` fills in the
///    author, the licence and the true pixel dimensions for those files.
///
/// The second call is not optional politeness. Most Commons photography is CC
/// BY-SA, which requires naming the photographer, so a photo we cannot credit is
/// a photo we are not allowed to show. `ImageProviderRegistry` drops anything
/// whose licence it cannot account for, and this provider is the thing that
/// makes sure that almost never happens.
///
/// In production these calls belong behind our own backend, both to cache them
/// and to keep a sane User-Agent on the Wikimedia APIs. The protocol does not
/// change when that moves.
struct WikimediaImageProvider: ImageProvider {
    let id = ImageProviderID.wikimedia

    let capabilities = ImageProviderCapabilities(
        bestFidelity: .exact,
        supportsPlaceID: true,
        supportsGeoSearch: false,
        supportsFreeTextSearch: true
    )

    var session: URLSession = .shared
    var languageCode = "en"

    func images(for query: ImageQuery, limit: Int) async throws -> [ImageResult] {
        guard limit > 0 else { return [] }

        // Ambience wants one strong photo from each of several articles, which
        // `pageimages` answers in a single request.
        if case .ambience(let articles) = query.subject {
            return try await leadImages(for: articles, limit: limit)
        }

        let articleTitles: [String]
        // Generous slack: the date and subject filters below throw a lot away,
        // and a card with two photos looks broken.
        let perArticleCap: Int
        switch query.subject {
        case .place(let place):
            articleTitles = [place.externalIDs.wikipediaTitle ?? place.name]
            perArticleCap = limit * 2 + 6
        case .ambience(let articles):
            articleTitles = articles
            perArticleCap = 1
        }

        // Ambience hits several articles at once; running them serially would
        // leave the first screen empty for a noticeable beat.
        let subject = query.subject
        let results: [[ImageResult]] = await withTaskGroup(
            of: (Int, [ImageResult]).self
        ) { group in
            for (index, title) in articleTitles.enumerated() {
                group.addTask {
                    do {
                        var candidates = try await mediaList(for: title)
                        if candidates.isEmpty, let resolved = try? await resolveTitle(title) {
                            candidates = (try? await mediaList(for: resolved)) ?? []
                        }
                        let hydrated = try await hydrate(
                            candidates: Array(candidates.prefix(perArticleCap)),
                            subject: subject
                        )
                        return (index, hydrated)
                    } catch {
                        // A miss on the exact title is common, so try search
                        // before giving up. This is what will keep the provider
                        // working once destination names come from the planner
                        // rather than from a fixture.
                        guard let resolved = try? await resolveTitle(title),
                              let candidates = try? await mediaList(for: resolved),
                              let hydrated = try? await hydrate(
                                  candidates: Array(candidates.prefix(perArticleCap)),
                                  subject: subject
                              )
                        else { return (index, []) }
                        return (index, hydrated)
                    }
                }
            }

            var buffer: [(Int, [ImageResult])] = []
            for await entry in group { buffer.append(entry) }
            return buffer.sorted { $0.0 < $1.0 }.map(\.1)
        }

        return Array(results.flatMap { $0 }.prefix(limit))
    }

    // MARK: - Step 1: which files are on the article

    private struct Candidate {
        var fileTitle: String        // "File:Nusfjord road, 2010 09.jpg"
        var caption: String?
        var isLead: Bool
        var displayURL: URL
    }

    private func mediaList(for articleTitle: String) async throws -> [Candidate] {
        let encoded = articleTitle
            .replacingOccurrences(of: " ", with: "_")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? articleTitle

        guard let url = URL(
            string: "https://\(languageCode).wikipedia.org/api/rest_v1/page/media-list/\(encoded)"
        ) else { throw ImageProviderError.notSupported }

        let (data, response) = try await session.data(for: request(for: url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ImageProviderError.transport("media-list \(articleTitle)")
        }

        let decoded = try JSONDecoder().decode(MediaListResponse.self, from: data)

        return decoded.items.compactMap { item -> Candidate? in
            guard item.type == "image", item.showInGallery != false else { return nil }
            guard Self.looksLikePhotograph(item.title) else { return nil }

            // A 2x entry means the original is at least ~1280px wide, which is a
            // decent proxy for "not a thumbnail-quality scan".
            let sources = item.srcset ?? []
            guard let best = sources.last, sources.count > 1 else { return nil }
            guard let url = Self.absoluteURL(best.src) else { return nil }

            return Candidate(
                fileTitle: item.title,
                caption: item.caption?.text,
                isLead: item.leadImage ?? false,
                displayURL: url
            )
        }
        // Lead image first: it is the one the article's editors chose to
        // represent the place.
        .sorted { $0.isLead && !$1.isLead }
    }

    /// The single representative photo for each of several articles, in one
    /// request. Used for the drifting background on the prompt screen.
    private func leadImages(for articles: [String], limit: Int) async throws -> [ImageResult] {
        var components = URLComponents(string: "https://\(languageCode).wikipedia.org/w/api.php")
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "titles", value: articles.joined(separator: "|")),
            .init(name: "prop", value: "pageimages"),
            .init(name: "piprop", value: "original|name"),
            .init(name: "pilimit", value: "50"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { throw ImageProviderError.notSupported }

        let (data, response) = try await session.data(for: request(for: url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ImageProviderError.transport("pageimages")
        }

        let decoded = try JSONDecoder().decode(PageImagesResponse.self, from: data)
        let candidates: [Candidate] = (decoded.query?.pages ?? []).compactMap { page in
            guard let name = page.pageimage,
                  let source = page.original?.source,
                  Self.looksLikePhotograph("File:" + name),
                  let url = Self.absoluteURL(source)
            else { return nil }

            return Candidate(
                fileTitle: "File:" + name,
                caption: page.title,
                isLead: true,
                displayURL: url
            )
        }

        let hydrated = try await hydrate(
            candidates: candidates,
            subject: .ambience(articles: articles)
        )
        return Array(hydrated.shuffled().prefix(limit))
    }

    /// Finds the closest article title for a free-text place name.
    private func resolveTitle(_ query: String) async throws -> String? {
        var components = URLComponents(string: "https://\(languageCode).wikipedia.org/w/api.php")
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "list", value: "search"),
            .init(name: "srsearch", value: query),
            .init(name: "srlimit", value: "1"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { return nil }

        let (data, response) = try await session.data(for: request(for: url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try JSONDecoder()
            .decode(SearchResponse.self, from: data)
            .query?.search?.first?.title
    }

    /// Filters out everything on a geography article that isn't a photograph
    /// someone would want to look at before booking a trip.
    ///
    /// Two categories to reject, and the second one matters more than it sounds.
    /// The obvious one is diagrams: maps, flags, climate charts, locator dots.
    /// The other is *archival* photography. Wikipedia place articles carry long
    /// history sections, so an unfiltered pull for the Faroe Islands leads with
    /// a black and white shot of British troops in 1940. Accurate to the
    /// article, useless for deciding where to go.
    private static func looksLikePhotograph(_ fileTitle: String) -> Bool {
        let lower = fileTitle.lowercased()
        guard lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") else { return false }

        // A pre-2000 year in the filename is the single strongest signal that
        // something is a historical image. Modern photos carry years too, but
        // they read as 2019 or 2024 and survive this.
        if lower.range(of: #"\b1\d{3}\b"#, options: .regularExpression) != nil { return false }

        let banned = [
            // Not photographs
            "map", "flag", "coat_of_arms", "coat of arms", "locator", "location",
            "diagram", "chart", "graph", "logo", "seal", "icon", "svg", "plot",
            "topograph", "geology", "climate", "population", "wappen", "montage",
            "montaje", "collage", "panorama_of_locator",
            // Archival or non-photographic depictions
            "engraving", "lithograph", "painting", "drawing", "sketch", "postcard",
            "stamp", "banknote", "coin", "portrait", "war", "troops", "soldier",
            "military", "occupation", "historical", "old_photo", "vintage",
            "century", "ruins_of", "cemetery", "grave",
            // Satellite and orbital imagery. Real photographs, and completely
            // useless for picturing yourself somewhere.
            "satellite", "sentinel", "landsat", "copernicus", "modis", "nasa",
            "_esa_", "from_space", "from space", "true_color", "true-color",
            "orbit", "topographic",
        ]
        return !banned.contains { lower.contains($0) }
    }

    /// Space agencies and mapping programmes credit themselves as the author,
    /// which catches satellite imagery that slipped past the filename filter.
    private static func isInstitutionalImagery(_ author: String?) -> Bool {
        guard let author = author?.lowercased() else { return false }
        return ["esa", "nasa", "copernicus", "usgs", "sentinel", "landsat", "noaa"]
            .contains { author.contains($0) }
    }

    /// Second pass on the metadata: reject anything whose capture date puts it
    /// outside living memory of what the place currently looks like.
    private static func isRecentEnough(_ raw: String?) -> Bool {
        guard let raw, !raw.isEmpty else { return true }   // unknown date, give it the benefit
        guard let match = raw.range(of: #"\b(1\d{3}|20\d{2})\b"#, options: .regularExpression),
              let year = Int(raw[match])
        else { return true }
        return year >= 2000
    }

    private static func absoluteURL(_ raw: String) -> URL? {
        var string = raw.hasPrefix("//") ? "https:" + raw : raw
        // Strip Wikimedia's analytics query so the URL is a clean cache key.
        if let index = string.firstIndex(of: "?") { string = String(string[..<index]) }
        return URL(string: string)
    }

    // MARK: - Step 2: who took it, under what licence, at what size

    private func hydrate(candidates: [Candidate], subject: ImageSubject) async throws -> [ImageResult] {
        guard !candidates.isEmpty else { return [] }

        let titles = candidates.map(\.fileTitle).joined(separator: "|")
        var components = URLComponents(
            string: "https://\(languageCode).wikipedia.org/w/api.php"
        )
        components?.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "titles", value: titles),
            .init(name: "prop", value: "imageinfo"),
            .init(name: "iiprop", value: "extmetadata|dimensions|url"),
            .init(
                name: "iiextmetadatafilter",
                value: "Artist|LicenseShortName|ImageDescription|DateTimeOriginal"
            ),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        guard let url = components?.url else { throw ImageProviderError.notSupported }

        let (data, response) = try await session.data(for: request(for: url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ImageProviderError.transport("imageinfo")
        }

        let decoded = try JSONDecoder().decode(ImageInfoResponse.self, from: data)
        let byTitle = Dictionary(
            (decoded.query?.pages ?? []).map { ($0.title, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let isPlace: Bool = {
            if case .place = subject { return true }
            return false
        }()

        return candidates.compactMap { candidate -> ImageResult? in
            // The API normalises underscores to spaces in the returned titles.
            let normalized = candidate.fileTitle.replacingOccurrences(of: "_", with: " ")
            let info = byTitle[normalized]?.imageinfo?.first
            let meta = info?.extmetadata

            let license = Self.license(from: meta?.LicenseShortName?.value)
            // The registry would drop these anyway; skipping here saves the work.
            guard license.isSafeToDisplay else { return nil }
            guard Self.isRecentEnough(meta?.DateTimeOriginal?.value) else { return nil }

            // Keeping artworks out of place galleries. Paintings and engravings
            // on Commons are almost always tagged public domain because their
            // copyright expired, whereas a photograph someone took last summer
            // carries a CC licence they chose. Without this, the Lofoten gallery
            // ends on a hazy 19th century oil painting of fishing boats.
            //
            // Public domain is still allowed when the file carries a modern
            // capture date, because rejecting it outright was thinning some
            // carousels down to two photographs.
            if isPlace, !license.isCreativeCommons {
                guard meta?.DateTimeOriginal?.value?.isEmpty == false else { return nil }
            }

            let author = Self.tidyAuthor(meta?.Artist?.value.map(Self.strippingHTML))
            guard !Self.isInstitutionalImagery(author) else { return nil }
            let description = candidate.caption
                ?? meta?.ImageDescription?.value.map(Self.strippingHTML)

            let aspect: Double = {
                guard let width = info?.width, let height = info?.height, height > 0 else { return 1.5 }
                return Double(width) / Double(height)
            }()

            return ImageResult(
                id: "wikimedia:\(candidate.fileTitle)",
                providerID: .wikimedia,
                remoteURL: candidate.displayURL,
                thumbnailURL: candidate.displayURL,
                aspectRatio: aspect,
                altText: description ?? Self.readableName(from: candidate.fileTitle),
                caption: description,
                attribution: Attribution(
                    authorName: author,
                    sourceName: "Wikimedia Commons",
                    sourceURL: Self.commonsPage(for: candidate.fileTitle),
                    license: license
                ),
                fidelity: fidelity(for: subject, isLead: candidate.isLead)
            )
        }
    }

    /// A photo the article itself uses is strong evidence it depicts the place.
    /// Anything further down the page is a weaker claim, and gets badged as such.
    private func fidelity(for subject: ImageSubject, isLead: Bool) -> SubjectFidelity {
        switch subject {
        case .ambience: return .decorative
        case .place: return isLead ? .exact : .nearby
        }
    }

    private static func license(from shortName: String?) -> PhotoLicense {
        guard let shortName, !shortName.isEmpty else { return .unknown }
        let lower = shortName.lowercased()
        if lower.contains("public domain") || lower.contains("pd-") || lower == "cc0" {
            return .publicDomain
        }
        if lower.hasPrefix("cc") {
            return .creativeCommons(.init(code: shortName))
        }
        if lower.contains("gfdl") {
            // Free, but with attribution obligations, so treat it like CC BY-SA.
            return .creativeCommons(.init(code: shortName))
        }
        return .unknown
    }

    private static func strippingHTML(_ html: String) -> String {
        html
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#039;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Commons authorship is a free text field, so it arrives as anything from
    /// "Ximonic" to "This Photo was taken by Supanut Arunoprayote and is
    /// licensed under...". A credit line has one job, which is to name the
    /// person, so pull the name back out of the sentence.
    private static func tidyAuthor(_ raw: String?) -> String? {
        guard var author = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !author.isEmpty else {
            return nil
        }

        for marker in ["taken by ", "photo by ", "photograph by ", "author: ", "by "] {
            if let range = author.range(of: marker, options: .caseInsensitive) {
                author = String(author[range.upperBound...])
                break
            }
        }

        // Commons usernames arrive as "User: (WT-shared) Anyludes at wts
        // wikivoyage". Strip the scaffolding and keep the handle.
        if let range = author.range(of: "user:", options: .caseInsensitive) {
            author = String(author[range.upperBound...])
        }
        author = author.replacingOccurrences(
            of: #"\([A-Za-z-]+\)"#, with: "", options: .regularExpression
        )
        if let range = author.range(of: " at ", options: .caseInsensitive) {
            author = String(author[..<range.lowerBound])
        }

        // Drop trailing licence boilerplate that often follows the name.
        for terminator in ["licensed under", " under ", ". ", ", CC", " CC BY", " (http"] {
            if let range = author.range(of: terminator, options: .caseInsensitive) {
                author = String(author[..<range.lowerBound])
            }
        }

        author = author.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,;:-"))

        guard !author.isEmpty else { return nil }
        // Anything still this long is a paragraph, not a name.
        guard author.count <= 48 else { return String(author.prefix(45)) + "…" }
        return author
    }

    private static func readableName(from fileTitle: String) -> String {
        fileTitle
            .replacingOccurrences(of: "File:", with: "")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: #"\.(jpg|jpeg)$"#, with: "", options: [.regularExpression, .caseInsensitive])
    }

    private static func commonsPage(for fileTitle: String) -> URL? {
        let encoded = fileTitle
            .replacingOccurrences(of: " ", with: "_")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? fileTitle
        return URL(string: "https://commons.wikimedia.org/wiki/\(encoded)")
    }

    private func request(for url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        // Wikimedia asks API clients to identify themselves.
        request.setValue(
            "VisualVacationPlanner/1.0 (prototype; contact via app store listing)",
            forHTTPHeaderField: "User-Agent"
        )
        request.timeoutInterval = 15
        return request
    }
}

// MARK: - Wire formats

private struct MediaListResponse: Decodable {
    struct Item: Decodable {
        struct Caption: Decodable { var text: String? }
        struct Source: Decodable { var src: String }

        var title: String
        var type: String?
        var leadImage: Bool?
        var showInGallery: Bool?
        var caption: Caption?
        var srcset: [Source]?
    }

    var items: [Item]
}

private struct SearchResponse: Decodable {
    struct Query: Decodable { var search: [Hit]? }
    struct Hit: Decodable { var title: String }
    var query: Query?
}

private struct ImageInfoResponse: Decodable {
    struct Query: Decodable { var pages: [Page]? }

    struct Page: Decodable {
        var title: String
        var imageinfo: [Info]?
    }

    struct Info: Decodable {
        var width: Int?
        var height: Int?
        var extmetadata: ExtMetadata?
    }

    struct ExtMetadata: Decodable {
        var Artist: Value?
        var LicenseShortName: Value?
        var ImageDescription: Value?
        var DateTimeOriginal: Value?

        struct Value: Decodable { var value: String? }
    }

    var query: Query?
}

private struct PageImagesResponse: Decodable {
    struct Query: Decodable { var pages: [Page]? }

    struct Page: Decodable {
        var title: String
        var pageimage: String?
        var original: Original?
    }

    struct Original: Decodable {
        var source: String
        var width: Int?
        var height: Int?
    }

    var query: Query?
}
