import SwiftUI

/// The composition root.
///
/// Every swap in the build plan, sample planner to Claude-backed planner,
/// sample images to Google Places + Wikimedia, happens in this file and nowhere
/// else. View models take these as dependencies and never construct their own,
/// so a preview and a live build differ by one line here.
@Observable
@MainActor
final class AppEnvironment {
    let planner: any TripPlanningService

    /// Photos of real places. Ordered strongest-claim-first: once they exist,
    /// Google Places and Wikimedia go at the front, Flickr behind them.
    let placeImages: ImageProviderRegistry

    /// Wallpaper for the prompt screen. A separate registry rather than another
    /// entry in `placeImages`, so a decorative source has no path at all to a
    /// screen that's making claims about somewhere real.
    let ambienceImages: ImageProviderRegistry

    init(
        planner: any TripPlanningService,
        placeImages: ImageProviderRegistry,
        ambienceImages: ImageProviderRegistry
    ) {
        self.planner = planner
        self.placeImages = placeImages
        self.ambienceImages = ambienceImages
    }

    /// What the app runs on today: fixture destinations, but real photographs.
    ///
    /// The sample image providers stay registered behind the live one. If
    /// Wikimedia is unreachable the cards degrade to colour fields rather than
    /// to empty frames, which is a much better offline story than a spinner
    /// that never resolves.
    static func live() -> AppEnvironment {
        AppEnvironment(
            planner: CatalogTripPlanningService(),
            placeImages: ImageProviderRegistry(
                providers: [WikimediaImageProvider(), SamplePlaceImageProvider()]
            ),
            ambienceImages: ImageProviderRegistry(
                providers: [WikimediaImageProvider(), SampleAmbienceImageProvider()]
            )
        )
    }

    /// Instant, deterministic, offline, for SwiftUI previews. Previews use the
    /// gradient providers on purpose so canvas rendering never waits on network.
    static func preview() -> AppEnvironment {
        AppEnvironment(
            planner: CatalogTripPlanningService(latency: .zero),
            placeImages: ImageProviderRegistry(
                providers: [SamplePlaceImageProvider(latency: .zero)]
            ),
            ambienceImages: ImageProviderRegistry(providers: [SampleAmbienceImageProvider()])
        )
    }
}
