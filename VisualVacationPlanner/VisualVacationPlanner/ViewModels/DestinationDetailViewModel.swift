import Foundation

/// Page 3. Loads a fuller photo set for one destination, and fills in its
/// ratings when they arrived thin.
///
/// The photo set asks for more than the card did, because this screen has room
/// for a carousel. The registry cache means the images already fetched for the
/// card come back instantly and only the extras hit the network.
///
/// Ratings need the same treatment for a different reason. A destination that
/// came from global discovery is ranked on its one-paragraph intro, which is
/// enough for one or two categories at most. This screen is looking at a single
/// place, so it can afford to pull the whole guide article and derive properly.
@Observable
@MainActor
final class DestinationDetailViewModel {
    private(set) var photos: [ImageResult] = []
    private(set) var ratings: [CategoryRating]
    private(set) var isLoading = false

    let destination: Destination
    private let request: TripRequest
    private let environment: AppEnvironment
    private let discovery = WikivoyageDestinationService()

    init(destination: Destination, request: TripRequest, environment: AppEnvironment) {
        self.destination = destination
        self.request = request
        self.environment = environment
        self.ratings = destination.ratings
    }

    func load() async {
        guard photos.isEmpty, !isLoading else { return }
        isLoading = true

        async let images = environment.placeImages.images(
            for: .place(destination.place, minimumFidelity: .representative),
            limit: 12
        )
        async let enriched = enrichedRatings()

        photos = await images
        if let enriched = await enriched, !enriched.isEmpty {
            ratings = enriched
        }
        isLoading = false
    }

    /// Only for destinations that arrived under-rated, which in practice means
    /// discovered ones. Authored catalog entries already carry better reasoning
    /// than anything derivable from text.
    private func enrichedRatings() async -> [CategoryRating]? {
        guard destination.ratings.count < 3 else { return nil }
        guard let title = destination.place.externalIDs.wikipediaTitle else { return nil }
        guard let extract = try? await discovery.fullExtract(forTitle: title) else { return nil }

        let derived = ExtractRatingDeriver.ratings(
            from: extract,
            excluding: destination.headline,
            limit: 8
        )
        guard !derived.isEmpty else { return nil }

        // Order by what the prompt asked about, then let anything else the guide
        // supports fill in behind it.
        let wanted = PromptInterpreter.criteria(from: request.latestText).categories
        let byCategory = Dictionary(
            derived.map { ($0.category, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let matched = wanted.compactMap { byCategory[$0] }
        let rest = derived.filter { rating in !matched.contains { $0.category == rating.category } }

        return Array((matched + rest).prefix(6))
    }
}
