import SwiftUI

@main
struct VisualVacationPlannerApp: App {
    /// The one place the app is wired up. Swapping in the real planner, or
    /// changing which image providers are used, is a change to `AppEnvironment`
    /// and nothing else.
    @State private var environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
        }
    }
}
