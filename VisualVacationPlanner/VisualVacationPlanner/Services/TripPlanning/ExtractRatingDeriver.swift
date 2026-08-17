import Foundation

/// Builds ratings for a discovered destination out of what its guide actually
/// says about it.
///
/// These used to be omitted entirely, on the grounds that a score with no
/// reasoning behind it is worse than no score. That was right about the danger
/// and wrong about the fix: it left most destinations with an empty ratings
/// section. So the scores are derived instead of invented, and the reason shown
/// under each one is a sentence lifted from the guide rather than a sentence we
/// made up. If the guide does not discuss a category, that category simply does
/// not appear.
///
/// They are weaker than the hand-written ratings in `DestinationCatalog`, which
/// have specific numbers and named trade-offs in them. That gap is what the
/// Claude API closes.
enum ExtractRatingDeriver {

    /// Words that, near a match, suggest the guide rates this highly.
    private static let intensifiers = [
        "world-class", "world class", "famous", "renowned", "best", "spectacular",
        "finest", "premier", "outstanding", "excellent", "superb", "unrivalled",
        "unrivaled", "most popular", "top", "great", "stunning", "major",
    ]

    /// Words that suggest the opposite.
    private static let diminishers = [
        "limited", "few", "little", "lacks", "lacking", "not much", "poor",
        "basic", "scarce", "avoid", "disappointing", "overrated", "crowded",
    ]

    private static let categoryKeywords: [(RatingCategory, [String])] = [
        (.beaches, ["beach", "beaches", "sand", "sandy", "swimming", "surf", "surfing", "seaside", "lagoon"]),
        // No bare "trail" or "climb": both matched things like "the usual
        // Tokyo-Kyoto-Osaka tourist trail", which is not hiking.
        (.hiking, ["hike", "hiking", "trek", "trekking", "hiking trail", "walking trail", "summit", "walking route", "footpath"]),
        (.nature, ["national park", "wildlife", "nature", "forest", "jungle", "rainforest", "scenery", "scenic", "landscape", "waterfall"]),
        (.culture, ["temple", "temples", "museum", "heritage", "unesco", "historic", "history", "ancient", "monument", "palace", "ruins", "architecture", "shrine"]),
        (.food, ["cuisine", "food", "restaurant", "restaurants", "dishes", "culinary", "market", "street food", "seafood", "dining"]),
        (.nightlife, ["nightlife", "bars", "clubs", "nightclub", "party", "partying", "live music"]),
        (.diving, ["diving", "dive", "snorkel", "snorkelling", "snorkeling", "reef", "coral"]),
        (.skiing, ["ski", "skiing", "snowboard", "piste", "slopes"]),
        (.wellness, ["spa", "hot spring", "thermal", "onsen", "yoga", "retreat", "wellness"]),
        (.walkability, ["walkable", "pedestrian", "on foot", "compact centre", "compact center", "car-free"]),
        (.solitude, ["off the beaten", "quiet", "remote", "secluded", "untouched", "unspoiled", "unspoilt", "uncrowded"]),
        (.familyFriendly, ["family", "families", "children", "kids"]),
        (.weather, ["climate", "sunny", "tropical", "dry season", "rainy season", "monsoon", "temperature", "warm year", "mild"]),
        (.cost, ["cheap", "inexpensive", "affordable", "budget", "expensive", "costly", "value for money"]),
        (.mountains, ["mountain", "mountains", "volcano", "volcanic", "peak", "peaks", "highland"]),
    ]

    /// Every category the text genuinely supports, strongest first.
    ///
    /// `excluding` drops a sentence that is already on screen, normally the
    /// headline, so a rating's justification isn't the line printed directly
    /// above it.
    static func ratings(from text: String, excluding: String? = nil, limit: Int = 8) -> [CategoryRating] {
        guard text.count > 80 else { return [] }

        var sentences = split(text)
        if let excluding {
            let target = excluding.trimmingCharacters(in: .whitespacesAndNewlines)
            let filtered = sentences.filter { $0 != target }
            // Only apply the exclusion if it leaves us something to work with.
            if !filtered.isEmpty { sentences = filtered }
        }
        // Gather every candidate sentence per category first, so that when two
        // categories want the same sentence the stronger one takes it and the
        // other falls back to its next best. Without this, a single sentence
        // about a remote location was showing up verbatim under both Hiking and
        // Solitude, which reads like a bug.
        struct Candidate {
            var category: RatingCategory
            var totalHits: Int
            /// Sentences that matched, best first.
            var sentences: [(text: String, hits: Int)]
        }

        var candidates: [Candidate] = []
        for (category, keywords) in categoryKeywords {
            var matches: [(text: String, hits: Int)] = []
            for sentence in sentences {
                let lower = sentence.lowercased()
                let hits = keywords.filter { lower.contains($0) }.count
                if hits > 0 { matches.append((sentence, hits)) }
            }
            guard !matches.isEmpty else { continue }
            candidates.append(
                Candidate(
                    category: category,
                    totalHits: matches.reduce(0) { $0 + $1.hits },
                    sentences: matches.sorted { $0.hits > $1.hits }
                )
            )
        }

        var used = Set<String>()
        var results: [CategoryRating] = []

        for candidate in candidates.sorted(by: { $0.totalHits > $1.totalHits }) {
            guard results.count < limit else { break }
            guard let pick = candidate.sentences.first(where: { !used.contains($0.text) }) else {
                continue
            }
            used.insert(pick.text)

            let lower = pick.text.lowercased()
            var stars = 3.0 + min(Double(candidate.totalHits - 1) * 0.5, 1.0)
            if intensifiers.contains(where: lower.contains) { stars += 0.5 }
            if diminishers.contains(where: lower.contains) { stars -= 1.0 }

            results.append(
                CategoryRating(
                    category: candidate.category,
                    stars: stars,
                    reason: trim(pick.text)
                )
            )
        }

        return results
    }

    private static func split(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if character == "." && current.trimmingCharacters(in: .whitespaces).count > 25 {
                sentences.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if tail.count > 25 { sentences.append(tail) }
        return sentences
    }

    /// Guide sentences run long. Keep them readable without cutting mid-word.
    private static func trim(_ sentence: String) -> String {
        var cleaned = sentence.trimmingCharacters(in: .whitespacesAndNewlines)

        // Wikivoyage numbers its "Cities" and "Other destinations" lists, and
        // the plain-text extract keeps the numbers, so sentences arrive looking
        // like "4 Kurashiki - site of one of Japan's largest...".
        cleaned = cleaned.replacingOccurrences(
            of: #"^\d{1,2}\s+"#, with: "", options: .regularExpression
        )
        guard cleaned.count > 190 else { return cleaned }
        let cut = cleaned.prefix(190)
        guard let lastSpace = cut.lastIndex(of: " ") else { return String(cut) + "…" }
        return String(cut[..<lastSpace]) + "…"
    }
}
