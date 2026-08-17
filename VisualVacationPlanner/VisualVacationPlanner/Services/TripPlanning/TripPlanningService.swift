import Foundation

/// Turns a free-text prompt into structured trip data.
///
/// Everything here returns plain `Codable` models, which is deliberate: the
/// production implementation will be a thin client for our own backend, which in
/// turn calls the Claude API and asks for structured JSON matching these exact
/// shapes. Keeping the protocol at the level of *domain objects* rather than
/// messages means the app never has to know whether the answer came from a
/// model, a cache, or a fixture.
///
/// Note what is absent: nothing here returns image URLs. The planner names real
/// places; the image layer decides what they look like. Letting a language model
/// hand us photo links is exactly how you end up with a picture of the wrong
/// beach.
protocol TripPlanningService: Sendable {
    /// Screen 2, a handful of candidate destinations, scored on whatever the
    /// prompt actually cared about.
    func destinationOptions(for request: TripRequest) async throws -> DestinationOptions

    /// Screen 4, the day-by-day plan for a chosen destination.
    func itinerary(for destination: Destination, request: TripRequest) async throws -> Itinerary
}

enum TripPlanningError: LocalizedError, Sendable {
    case emptyPrompt
    case noResults
    case malformedResponse(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .emptyPrompt:
            "Tell us a little about the trip first."
        case .noResults:
            "We couldn't find anywhere that fits. Try loosening one constraint."
        case .malformedResponse:
            "We got an answer we couldn't read. Try again?"
        case .transport:
            "Couldn't reach the planner. Check your connection and try again."
        }
    }
}
