import Foundation

/// Screen 2. Fetches the candidate destinations, then fills in their photos.
///
/// The two-phase load is the important bit, and it's the real production shape
/// rather than a convenience: the planner returns *place names*, and only then
/// can the image layer go and find pictures of them. Text lands first and the
/// cards fill in, which is also the better experience, since something is on
/// screen within a second instead of after both round trips.
@Observable
@MainActor
final class DestinationOptionsViewModel {

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded(DestinationOptions)
        case failed(String)
    }

    private(set) var state: LoadState = .idle

    /// Photos keyed by destination ID, filled in as each lookup returns.
    private(set) var photosByDestination: [String: [ImageResult]] = [:]

    private(set) var request: TripRequest

    private let environment: AppEnvironment

    // `deinit` on a `@MainActor` class is itself non-isolated, so this can't be
    // a normal actor-isolated stored property if `deinit` is going to cancel it
    //, `Task.cancel()` is safe to call from any context, so opting out of
    // isolation here is sound. `@ObservationIgnored` because `@Observable`'s
    // generated tracking accessors don't support `nonisolated` storage.
    @ObservationIgnored
    private nonisolated(unsafe) var photoTask: Task<Void, Never>?

    init(request: TripRequest, environment: AppEnvironment) {
        self.request = request
        self.environment = environment
    }

    deinit {
        photoTask?.cancel()
    }

    var options: DestinationOptions? {
        if case .loaded(let options) = state { return options }
        return nil
    }

    func load() async {
        guard case .idle = state else { return }
        await reload()
    }

    func reload() async {
        photoTask?.cancel()
        state = .loading
        photosByDestination = [:]

        do {
            let options = try await environment.planner.destinationOptions(for: request)
            guard !Task.isCancelled else { return }
            state = .loaded(options)
            startLoadingPhotos(for: options.destinations)
        } catch is CancellationError {
            return
        } catch let error as TripPlanningError {
            state = .failed(error.errorDescription ?? "Something went wrong.")
        } catch {
            state = .failed(TripPlanningError.transport("\(error)").errorDescription ?? "Something went wrong.")
        }
    }

    func photos(for destination: Destination) -> [ImageResult] {
        photosByDestination[destination.id] ?? []
    }

    /// Kicks off one lookup per destination, updating each card as its photos
    /// arrive rather than waiting for the slowest.
    private func startLoadingPhotos(for destinations: [Destination]) {
        let registry = environment.placeImages
        photoTask = Task { [weak self] in
            await withTaskGroup(of: (String, [ImageResult]).self) { group in
                for destination in destinations {
                    group.addTask {
                        let results = await registry.images(
                            for: .place(destination.place, minimumFidelity: .representative),
                            limit: 6
                        )
                        return (destination.id, results)
                    }
                }

                for await (destinationID, results) in group {
                    guard !Task.isCancelled else { return }
                    // Already on the main actor here, the outer `Task {}` was
                    // created from a `@MainActor` method and inherits that
                    // isolation, so this call doesn't cross domains.
                    self?.apply(photos: results, for: destinationID)
                }
            }
        }
    }

    private func apply(photos results: [ImageResult], for destinationID: String) {
        photosByDestination[destinationID] = results
    }
}
