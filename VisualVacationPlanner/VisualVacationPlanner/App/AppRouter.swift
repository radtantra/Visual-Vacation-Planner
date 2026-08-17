import SwiftUI

/// Every screen you can navigate to.
///
/// Cases for screens 3–5 are declared now even though only the first is stubbed,
/// because the shape of the stack is what decides whether "start over" and "swap
/// this out" are easy later. `TripRequest` rides along on each route so a
/// revision at any depth still has the full thread.
enum Route: Hashable {
    case destinationOptions(TripRequest)
    case destinationDetail(Destination, TripRequest)
    case itinerary(Destination, TripRequest)
    case placePhotos(ItineraryItem)
}

/// Owns the navigation stack.
///
/// Separate from the view models so "start over" is one call from anywhere
/// rather than a chain of dismissals.
@Observable
@MainActor
final class AppRouter {
    var path: [Route] = []

    func push(_ route: Route) {
        path.append(route)
    }

    func pop() {
        _ = path.popLast()
    }

    /// The "start over" affordance, back to an empty prompt field.
    func startOver() {
        path.removeAll()
    }
}
