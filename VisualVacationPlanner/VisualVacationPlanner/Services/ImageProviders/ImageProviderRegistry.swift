import Foundation

/// Fans a single image request out across the registered providers.
///
/// This is where "not hard-wired to one image source" actually lives. Callers
/// ask for photos of a `PlaceRef`; the registry picks who can answer, tries them
/// in priority order, enforces the fidelity floor and the licence rule on the
/// way back, and caches the result. Swapping Google Places in, or dropping
/// Flickr because its licence filtering turns out to be too fiddly, is a change
/// to one array at composition time.
///
/// An `actor` because the cache is shared mutable state touched from every
/// screen at once.
actor ImageProviderRegistry {

    /// Providers in the order they should be tried. Put the ones that can prove
    /// what they're showing first.
    private let providers: [any ImageProvider]

    private var cache: [ImageQuery: CacheEntry] = [:]
    private var inFlight: [ImageQuery: (task: Task<[ImageResult], Never>, limit: Int)] = [:]

    private let cacheLifetime: TimeInterval
    private let now: @Sendable () -> Date

    private struct CacheEntry {
        var results: [ImageResult]
        var storedAt: Date
        /// How many were asked for when this was fetched.
        ///
        /// Needed because the same place is requested at very different depths:
        /// an itinerary row wants one photo, and the deep dive for that same
        /// stop wants fourteen. Without this the deep dive was served the
        /// single cached image and showed a page with one photo on it.
        var fetchedLimit: Int

        /// True when this entry can satisfy a request for `limit` images.
        /// Either we already fetched at least that many, or the provider gave us
        /// fewer than we asked for, which means it has no more to give.
        func satisfies(limit: Int) -> Bool {
            fetchedLimit >= limit || results.count < fetchedLimit
        }
    }

    init(
        providers: [any ImageProvider],
        cacheLifetime: TimeInterval = 60 * 30,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.providers = providers
        self.cacheLifetime = cacheLifetime
        self.now = now
    }

    /// Best-effort image lookup. Never throws: a destination card with fewer
    /// photos is a worse card, not a broken screen.
    func images(for query: ImageQuery, limit: Int = 8) async -> [ImageResult] {
        if let entry = cache[query],
           now().timeIntervalSince(entry.storedAt) < cacheLifetime,
           entry.satisfies(limit: limit) {
            return Array(entry.results.prefix(limit))
        }

        // Collapse duplicate concurrent lookups, several cards can ask for the
        // same city at once on first load. Only join a request that was for at
        // least as many images, or the deeper caller gets short-changed.
        if let existing = inFlight[query], existing.limit >= limit {
            return Array(await existing.task.value.prefix(limit))
        }

        let task = Task<[ImageResult], Never> { [providers] in
            await Self.gather(query: query, limit: limit, from: providers)
        }
        inFlight[query] = (task, limit)

        let results = await task.value
        inFlight[query] = nil
        cache[query] = CacheEntry(results: results, storedAt: now(), fetchedLimit: limit)
        return Array(results.prefix(limit))
    }

    /// Warms the cache without blocking a view, used when a screen appears and
    /// we know the deep dive is one tap away.
    func prefetch(_ queries: [ImageQuery], limit: Int = 8) async {
        await withTaskGroup(of: Void.self) { group in
            for query in queries {
                group.addTask { _ = await self.images(for: query, limit: limit) }
            }
        }
    }

    func clearCache() {
        cache.removeAll()
    }

    private static func gather(
        query: ImageQuery,
        limit: Int,
        from providers: [any ImageProvider]
    ) async -> [ImageResult] {
        var collected: [ImageResult] = []
        var seenIDs = Set<String>()

        for provider in providers where provider.capabilities.canAttempt(query) {
            // Never pad real results with placeholder ones.
            if provider.capabilities.isFallbackOnly && !collected.isEmpty { continue }

            let batch: [ImageResult]
            do {
                batch = try await provider.images(for: query, limit: limit - collected.count)
            } catch {
                // A provider being down is normal. Fall through to the next one.
                continue
            }

            for image in batch {
                // Two invariants the rest of the app is allowed to assume:
                // nothing below the requested fidelity, and nothing we can't
                // legally show. Providers are asked to enforce these too; this
                // is the backstop.
                guard image.fidelity >= query.minimumFidelity else { continue }
                guard image.attribution.license.isSafeToDisplay else { continue }
                guard seenIDs.insert(image.id).inserted else { continue }
                collected.append(image)
            }

            // Stop as soon as we have enough *good* images rather than always
            // querying everyone, the later providers are the weaker ones.
            if collected.count >= limit { break }
        }

        // Strongest claims first, so the hero photo on a card is the one we're
        // most confident actually shows the place. `sorted(by:)` isn't stable,
        // so tie-break on arrival order to keep provider ranking meaningful.
        return collected
            .enumerated()
            .sorted { lhs, rhs in
                lhs.element.fidelity == rhs.element.fidelity
                    ? lhs.offset < rhs.offset
                    : lhs.element.fidelity > rhs.element.fidelity
            }
            .map(\.element)
    }
}
