import Foundation

/// Page 4. Builds the day by day plan, then fills in a photograph for each stop.
///
/// Same two-phase shape as page 2, for the same reason: the planner produces
/// place names, and only then can the image layer find pictures of them. The
/// plan appears immediately and the photographs land underneath it.
@Observable
@MainActor
final class ItineraryViewModel {

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded(Itinerary)
        case failed(String)
    }

    private(set) var state: LoadState = .idle
    /// One hero photo per stop, keyed by item ID.
    private(set) var photosByItem: [String: ImageResult] = [:]

    let destination: Destination
    private let request: TripRequest
    private let environment: AppEnvironment

    @ObservationIgnored
    private nonisolated(unsafe) var photoTask: Task<Void, Never>?

    init(destination: Destination, request: TripRequest, environment: AppEnvironment) {
        self.destination = destination
        self.request = request
        self.environment = environment
    }

    deinit { photoTask?.cancel() }

    var itinerary: Itinerary? {
        if case .loaded(let itinerary) = state { return itinerary }
        return nil
    }

    func load() async {
        guard case .idle = state else { return }
        state = .loading
        do {
            let itinerary = try await environment.planner.itinerary(for: destination, request: request)
            guard !Task.isCancelled else { return }
            state = .loaded(itinerary)
            startLoadingPhotos(for: itinerary.allItems)
        } catch let error as TripPlanningError {
            state = .failed(error.errorDescription ?? "Something went wrong.")
        } catch {
            state = .failed("Couldn't build an itinerary. Try again?")
        }
    }

    func photo(for item: ItineraryItem) -> ImageResult? {
        photosByItem[item.id]
    }

    private func startLoadingPhotos(for items: [ItineraryItem]) {
        let registry = environment.placeImages
        photoTask = Task { [weak self] in
            await withTaskGroup(of: (String, ImageResult?).self) { group in
                for item in items {
                    guard let place = item.place else { continue }
                    group.addTask {
                        let results = await registry.images(
                            for: .place(place, minimumFidelity: .representative),
                            limit: 1
                        )
                        return (item.id, results.first)
                    }
                }
                for await (itemID, image) in group {
                    guard !Task.isCancelled else { return }
                    // Already on the main actor: the outer `Task {}` inherits
                    // isolation from this `@MainActor` type.
                    self?.apply(image, for: itemID)
                }
            }
        }
    }

    private func apply(_ image: ImageResult?, for itemID: String) {
        guard let image else { return }
        photosByItem[itemID] = image
    }
}
