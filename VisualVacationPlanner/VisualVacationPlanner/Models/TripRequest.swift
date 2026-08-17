import Foundation

/// What the user typed, and everything that has happened to it since.
///
/// Modelled as a transcript rather than a single string because of the
/// "swap this out / change the itinerary / start over" requirement. Revisions
/// are appended, so the planner always sees the full thread and a revision reads
/// as a continuation rather than a fresh query with no memory.
struct TripRequest: Hashable, Codable, Sendable, Identifiable {
    var id: UUID
    var turns: [Turn]
    var createdAt: Date

    struct Turn: Hashable, Codable, Sendable, Identifiable {
        var id: UUID
        var role: Role
        var text: String

        enum Role: String, Codable, Sendable {
            /// The original free-text prompt.
            case initialPrompt
            /// "Swap Lisbon for somewhere colder", "make it 5 days".
            case revision
        }

        init(id: UUID = UUID(), role: Role, text: String) {
            self.id = id
            self.role = role
            self.text = text
        }
    }

    init(prompt: String, id: UUID = UUID(), createdAt: Date = .now) {
        self.id = id
        self.turns = [Turn(role: .initialPrompt, text: prompt)]
        self.createdAt = createdAt
    }

    /// The original prompt, used as the screen header.
    var initialPrompt: String {
        turns.first(where: { $0.role == .initialPrompt })?.text ?? ""
    }

    var latestText: String {
        turns.last?.text ?? initialPrompt
    }

    var hasRevisions: Bool {
        turns.contains { $0.role == .revision }
    }

    func appending(revision: String) -> TripRequest {
        var copy = self
        copy.turns.append(Turn(role: .revision, text: revision))
        return copy
    }
}
