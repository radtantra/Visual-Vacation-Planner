import Foundation

/// Screen 1. Holds the draft prompt and the wallpaper behind it.
@Observable
@MainActor
final class PromptEntryViewModel {
    var promptText: String = ""
    private(set) var ambientImages: [ImageResult] = []

    let examplePrompts = SampleData.examplePrompts

    private let environment: AppEnvironment

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    var canSubmit: Bool {
        promptText.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3
    }

    func loadAmbientImages() async {
        guard ambientImages.isEmpty else { return }
        let query = ImageQuery.ambience(articles: SampleData.ambientArticles)
        ambientImages = await environment.ambienceImages.images(
            for: query,
            limit: SampleData.ambientArticles.count
        )
    }

    func useExample(_ example: String) {
        promptText = example
    }

    /// `nil` if the field isn't ready, the button is disabled in that case, so
    /// this is belt-and-braces for the keyboard submit path.
    func makeRequest() -> TripRequest? {
        let trimmed = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return nil }
        return TripRequest(prompt: trimmed)
    }
}
