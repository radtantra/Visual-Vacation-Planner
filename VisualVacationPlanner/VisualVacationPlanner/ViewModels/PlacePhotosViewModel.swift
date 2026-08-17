import Foundation

/// Page 5. Every photograph we can find of one specific stop.
///
/// Asks for a deep set rather than the one or two the itinerary row needed. The
/// registry cache means the photo already on screen comes back instantly and
/// only the extras hit the network.
@Observable
@MainActor
final class PlacePhotosViewModel {
    private(set) var photos: [ImageResult] = []
    private(set) var isLoading = false
    private(set) var didFinish = false

    let item: ItineraryItem
    private let environment: AppEnvironment

    init(item: ItineraryItem, environment: AppEnvironment) {
        self.item = item
        self.environment = environment
    }

    var place: PlaceRef? { item.place }

    func load() async {
        guard photos.isEmpty, !isLoading, let place = item.place else {
            didFinish = true
            return
        }
        isLoading = true
        photos = await environment.placeImages.images(
            for: .place(place, minimumFidelity: .representative),
            limit: 14
        )
        isLoading = false
        didFinish = true
    }
}
