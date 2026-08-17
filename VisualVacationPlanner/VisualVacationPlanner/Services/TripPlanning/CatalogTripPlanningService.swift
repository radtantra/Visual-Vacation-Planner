import Foundation

/// Ranks the destination catalog against a parsed prompt.
///
/// This is the stand-in for the Claude API, and it is a real ranking rather than
/// a fixed list: the same twelve places, scored differently, produce genuinely
/// different answers for "cold cliffs, nobody around" and "warm, walkable, cheap
/// food". That matters because responding to the prompt is the whole product,
/// and it is the thing that was most obviously fake before.
///
/// When the Claude-backed implementation lands it replaces this type and nothing
/// else. The seams that make that a one-line change are `TripPlanningService`
/// and `TripCriteria`.
struct CatalogTripPlanningService: TripPlanningService {

    /// How long to pretend the model is thinking.
    var latency: Duration = .milliseconds(1_100)

    /// Flip on in a preview to exercise the error state.
    var failureMode: TripPlanningError?

    /// Global destination discovery. The catalog alone cannot answer "somewhere
    /// in Indonesia".
    var discovery = WikivoyageDestinationService()

    func destinationOptions(for request: TripRequest) async throws -> DestinationOptions {
        let prompt = request.latestText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { throw TripPlanningError.emptyPrompt }

        if latency > .zero { try await Task.sleep(for: latency) }
        if let failureMode { throw failureMode }

        let combined = request.combinedText
        let criteria = PromptInterpreter.criteria(from: combined)
        let named = PromptInterpreter.placeCandidates(in: combined)

        var pool = DestinationCatalog.all

        if named.isEmpty {
            // No place named, so the catalog's authored content leads and
            // Wikivoyage search widens the field beyond twelve options.
            let discovered = (try? await discovery.destinations(matching: combined, limit: 10)) ?? []
            pool += discovered
        } else {
            // A named place is the strongest signal in any travel prompt, and
            // getting it wrong is the most obvious possible failure. Discovery
            // becomes the primary source, and catalog entries survive only if
            // they are genuinely in that place.
            var discovered: [DestinationCatalog.Entry] = []
            for place in named {
                guard discovered.count < 16 else { break }
                discovered += (try? await discovery.destinations(inside: place, limit: 14)) ?? []
            }

            let relevantCatalog = DestinationCatalog.all.filter { entry in
                named.contains { Self.entry(entry, isIn: $0) }
            }

            if discovered.isEmpty && relevantCatalog.isEmpty {
                // We could not resolve the place at all. Fall back to the
                // catalog rather than showing nothing, and the ranking below
                // will at least honour the rest of the prompt.
                pool = DestinationCatalog.all
            } else {
                pool = relevantCatalog + discovered
            }
        }

        var scored = pool
            .map { (entry: $0, score: Self.score($0, against: criteria)) }
            .sorted { $0.score > $1.score }

        // A revision should visibly change the answer even when it barely moves
        // the criteria, otherwise "swap these out" appears to do nothing.
        if request.hasRevisions, scored.count > 1 {
            scored = Array(scored.dropFirst()) + Array(scored.prefix(1))
        }

        let chosen = Self.relevant(in: scored, max: 10)
        guard !chosen.isEmpty else { throw TripPlanningError.noResults }

        return DestinationOptions(
            categories: criteria.categories,
            destinations: chosen.map { $0.destination.presented(for: criteria) }
        )
    }

    /// Takes the results that are actually good matches, not the top N.
    ///
    /// The brief is "about ten, but only as many as are genuinely relevant".
    /// So this cuts relative to the best match rather than to a fixed count: if
    /// three places fit the prompt well and the fourth is a stretch, three is
    /// the right answer and padding out to ten actively makes the page worse.
    private static func relevant(
        in scored: [(entry: DestinationCatalog.Entry, score: Double)],
        max limit: Int
    ) -> [DestinationCatalog.Entry] {
        guard let best = scored.first?.score else { return [] }

        // When the best match is itself weak, everything is a guess, so keep the
        // shortlist very short rather than filling the page with noise.
        let floor = best > 0 ? best * 0.45 : best - 8

        let kept = scored.filter { $0.score >= floor }.prefix(limit)
        // Never return nothing just because the scoring was pessimistic.
        return Array((kept.isEmpty ? scored.prefix(3) : kept).map(\.entry))
    }

    /// Whether an authored catalog entry actually sits in the named place, so a
    /// prompt about Indonesia can never surface Japan just for sharing a
    /// continent.
    private static func entry(_ entry: DestinationCatalog.Entry, isIn place: String) -> Bool {
        let needle = place.lowercased()
        let haystack = [
            entry.destination.name,
            entry.destination.place.country,
            entry.destination.place.adminArea,
            entry.destination.place.locality,
            entry.traits.region.label,
        ]
        .compactMap { $0?.lowercased() }
        return haystack.contains { $0.contains(needle) || needle.contains($0) }
    }

    func itinerary(for destination: Destination, request: TripRequest) async throws -> Itinerary {
        if latency > .zero { try await Task.sleep(for: latency) }
        if let failureMode { throw failureMode }

        let criteria = PromptInterpreter.criteria(from: request.combinedText)

        // Authored stops when we have them, otherwise read the destination's own
        // Wikivoyage article for what to see and do there.
        var stops = DestinationCatalog.stops(for: destination.id)
        if stops.isEmpty {
            let title = destination.place.externalIDs.wikipediaTitle ?? destination.name
            stops = (try? await discovery.stops(
                forDestinationTitle: title,
                country: destination.place.country
            )) ?? []
        }
        guard !stops.isEmpty else { throw TripPlanningError.noResults }

        let idealDays = DestinationCatalog.entry(for: destination.id)?.traits.idealDays.lowerBound
        return ItineraryBuilder.build(
            destination: destination,
            stops: stops,
            days: criteria.durationDays ?? idealDays ?? 4
        )
    }

    // MARK: - Scoring

    /// Higher is better. The weights are deliberately blunt: what matters is
    /// that every signal the interpreter can extract moves the ranking, and that
    /// the earliest thing someone mentioned counts for most.
    private static func score(_ entry: DestinationCatalog.Entry, against criteria: TripCriteria) -> Double {
        var score = 0.0
        let destination = entry.destination
        let traits = entry.traits
        let ratingsByCategory = Dictionary(
            destination.ratings.map { ($0.category, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // Categories, weighted by the order they appeared in the prompt.
        for (index, category) in criteria.categories.enumerated() {
            let weight = 6.0 - Double(index)
            if let rating = ratingsByCategory[category] {
                // Centre on 3 so a weak score actively hurts rather than just
                // failing to help. Somewhere rated 1.5 on weather should lose to
                // somewhere rated 4 when weather is what was asked about.
                score += weight * (rating.stars - 3.0)
            } else {
                // No authored rating means we can't speak to it. Mild penalty,
                // so places we actually know about on this axis rank higher.
                score -= weight * 0.5
            }
        }

        if let wanted = criteria.climate {
            score += 8.0 - Double(traits.climate.distance(to: wanted)) * 4.0
        }

        let terrainOverlap = criteria.terrain.intersection(traits.terrain).count
        score += Double(terrainOverlap) * 4.0
        if !criteria.terrain.isEmpty && terrainOverlap == 0 { score -= 5.0 }

        if !criteria.regions.isEmpty {
            score += criteria.regions.contains(traits.region) ? 14.0 : -8.0
        }

        if let ceiling = criteria.maxDailyBudgetUSD, let budget = destination.budget {
            // Judge on the low end: a range of 80 to 150 is reachable on a 100
            // budget if you choose carefully.
            if budget.low <= ceiling {
                score += 8.0
            } else {
                score -= Double(min(budget.low - ceiling, 120)) / 10.0
            }
        }

        if criteria.avoidsCrowds {
            score += Double(5 - traits.crowding) * 3.0
        }

        if let days = criteria.durationDays {
            if traits.idealDays.contains(days) {
                score += 5.0
            } else {
                let nearest = days < traits.idealDays.lowerBound
                    ? traits.idealDays.lowerBound - days
                    : days - traits.idealDays.upperBound
                score -= Double(min(nearest, 8))
            }
        }

        // Someone who names a place should see it.
        let haystack = "\(destination.name) \(destination.place.country ?? "") \(destination.place.adminArea ?? "")".lowercased()
        if criteria.namedPlaces.contains(where: { haystack.contains($0) }) { score += 20.0 }

        return score
    }
}

private extension Destination {
    /// Reorders and trims the ratings so the detail screen shows what the prompt
    /// actually asked about, in the order it was asked, rather than a fixed set.
    ///
    /// Categories with no authored rating are dropped rather than invented. A
    /// missing score is more honest than a made-up one, and the ranking already
    /// prefers destinations we can speak to.
    func presented(for criteria: TripCriteria) -> Destination {
        guard !criteria.categories.isEmpty else { return self }
        var copy = self
        let byCategory = Dictionary(
            ratings.map { ($0.category, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let matched = criteria.categories.compactMap { byCategory[$0] }
        // Never leave the detail screen with nothing to show.
        copy.ratings = matched.isEmpty ? Array(ratings.prefix(4)) : matched
        return copy
    }
}

private extension TripRequest {
    /// The original prompt plus any revisions, so a revision refines rather than
    /// replaces what the planner knows.
    var combinedText: String {
        turns.map(\.text).joined(separator: ". ")
    }
}
