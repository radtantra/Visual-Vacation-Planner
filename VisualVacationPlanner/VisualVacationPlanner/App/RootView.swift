import SwiftUI

/// Owns the one navigation stack, so every screen can push and "start over"
/// works from any depth.
struct RootView: View {
    @State private var router = AppRouter()

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.path) {
            PromptEntryView()
                .navigationDestination(for: Route.self) { route in
                    destination(for: route)
                }
        }
        .environment(router)
        .tint(Theme.Palette.accent)
        // Photographs read as the subject on a dark ground; on white they read
        // as illustrations of the text. Deliberate, not a missing light mode.
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .destinationOptions(let request):
            DestinationOptionsView(request: request)
        case .destinationDetail(let destination, let request):
            DestinationDetailView(destination: destination, request: request)
        case .itinerary(let destination, let request):
            ItineraryView(destination: destination, request: request)
        case .placePhotos(let item):
            PlacePhotosView(item: item)
        }
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.preview())
}
