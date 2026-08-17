import Foundation

/// Lays a destination's signature stops out across a number of days.
///
/// Deliberately simple. The real version comes from the planner in step 2; this
/// exists so page 4 has a plausibly shaped itinerary to render, with each day
/// ordered by time of day and given a title drawn from what is actually in it.
enum ItineraryBuilder {

    static func build(destination: Destination, stops: [ItineraryItem], days requestedDays: Int) -> Itinerary {
        let stops = stops.sorted { ($0.timeOfDay ?? .morning) < ($1.timeOfDay ?? .morning) }
        // Two or three things a day is a real trip. Any more and it's a list.
        let dayCount = max(2, min(requestedDays, Int(ceil(Double(stops.count) / 2.0)) + 1))

        var buckets: [[ItineraryItem]] = Array(repeating: [], count: dayCount)
        // Transit first, then spread the rest round-robin so no day is empty and
        // the heavy days land early while people still have energy.
        var cursor = 0
        for stop in stops.sorted(by: transitFirst) {
            buckets[cursor % dayCount].append(stop)
            cursor += 1
        }

        let days = buckets.enumerated().map { index, items in
            let ordered = items.sorted { ($0.timeOfDay ?? .morning) < ($1.timeOfDay ?? .morning) }
            return ItineraryDay(
                id: "\(destination.id)-day-\(index + 1)",
                dayNumber: index + 1,
                title: title(for: ordered, dayNumber: index + 1, of: dayCount),
                items: ordered
            )
        }

        return Itinerary(
            id: "itinerary-\(destination.id)",
            destinationID: destination.id,
            days: days,
            notes: [
                destination.caveat,
                destination.bestTimeToVisit.map { "Best window: \($0)" },
                destination.budget.map { "Budget roughly \($0.formatted)" },
            ].compactMap { $0 }
        )
    }

    private static func transitFirst(_ lhs: ItineraryItem, _ rhs: ItineraryItem) -> Bool {
        let rank: (ItineraryItem) -> Int = { item in
            switch item.kind {
            case .transit: 0
            case .lodging: 1
            default: 2
            }
        }
        return rank(lhs) < rank(rhs)
    }

    /// Titles come from the day's contents rather than a generic "Day 3".
    ///
    /// Candidates are tried in order and anything that exactly repeats the first
    /// stop's own title is skipped, because the heading sits directly above that
    /// stop and printing the same sentence twice looks like a bug.
    private static func title(for items: [ItineraryItem], dayNumber: Int, of total: Int) -> String {
        let firstTitle = items.first?.title

        var candidates: [String] = []
        if dayNumber == 1, items.contains(where: { $0.kind == .transit }) {
            candidates.append("Arrive, and don't try to do anything")
        }
        if let hike = items.first(where: { $0.kind == .hike }) {
            candidates.append(hike.title)
        }
        if let anchor = items.first(where: { $0.kind == .sight || $0.kind == .activity }) {
            candidates.append(anchor.title)
        }
        if let place = items.compactMap(\.place).first {
            candidates.append("Around \(place.name)")
        }
        candidates.append(dayNumber == total ? "The slow last day" : "Day \(dayNumber)")

        return candidates.first { $0 != firstTitle } ?? "Day \(dayNumber)"
    }
}
