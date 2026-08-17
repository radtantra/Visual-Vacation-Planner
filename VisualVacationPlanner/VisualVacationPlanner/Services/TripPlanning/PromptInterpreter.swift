import Foundation

/// Turns free text into something rankable.
///
/// This is the piece that will be replaced by the Claude API in step 2, and the
/// reason it's worth having now is that it pins down the contract: whatever does
/// the interpreting, the rest of the app consumes a `TripCriteria`. Swapping a
/// keyword matcher for a language model shouldn't touch the planner, the scoring
/// or any view.
///
/// It is a keyword matcher, and it is not pretending otherwise. It handles the
/// things people actually put in travel prompts (a mood, a budget, a duration, a
/// region, a couple of activities) and ignores the rest.
enum PromptInterpreter {

    static func criteria(from prompt: String) -> TripCriteria {
        let text = prompt.lowercased()

        var criteria = TripCriteria()
        criteria.categories = categories(in: text)
        criteria.climate = climate(in: text)
        criteria.terrain = terrain(in: text)
        criteria.regions = regions(in: text)
        criteria.maxDailyBudgetUSD = dailyBudget(in: text)
        criteria.durationDays = durationDays(in: text)
        criteria.avoidsCrowds = mentionsAvoidingCrowds(in: text)
        criteria.namedPlaces = namedPlaces(in: text)
        return criteria
    }

    // MARK: - Categories

    /// Ordered by where the keyword appears, so the first thing someone mentions
    /// is treated as the thing they care most about.
    private static let categoryKeywords: [(RatingCategory, [String])] = [
        (.hiking, ["hike", "hiking", "trek", "trekking", "trail", "walk for days", "summit", "backpack"]),
        (.beaches, ["beach", "beaches", "sand", "swim", "swimming", "surf", "snorkel", "seaside"]),
        (.food, ["food", "eat", "eating", "restaurant", "cuisine", "culinary", "market", "wine", "coffee"]),
        (.nightlife, ["nightlife", "bar", "bars", "club", "clubs", "party", "live music", "out late"]),
        (.cost, ["cheap", "budget", "affordable", "value", "expensive", "money", "a day", "per day"]),
        (.weather, ["warm", "hot", "cold", "sun", "sunny", "rain", "snow", "weather", "climate", "dry"]),
        (.accessibility, ["accessible", "accessibility", "wheelchair", "step-free", "mobility", "flat"]),
        (.culture, ["culture", "cultural", "museum", "history", "historic", "art", "architecture", "temple", "ruins"]),
        (.solitude, ["quiet", "solitude", "remote", "empty", "crowd", "crowds", "crowded", "touristy",
                     "off the beaten", "overrun", "hardly anyone", "nobody", "few people"]),
        (.nature, ["nature", "wild", "wildlife", "forest", "landscape", "scenery", "scenic", "mountains"]),
        (.familyFriendly, ["family", "kids", "children", "toddler", "grandparents"]),
        (.walkability, ["walkable", "walk everywhere", "car-free", "no car", "on foot", "pedestrian"]),
        (.wellness, ["spa", "onsen", "thermal", "hot spring", "relax", "relaxing", "wellness", "unwind"]),
        (.diving, ["dive", "diving", "scuba", "reef"]),
        (.skiing, ["ski", "skiing", "snowboard", "powder", "slopes"]),
    ]

    private static func categories(in text: String) -> [RatingCategory] {
        let hits: [(RatingCategory, Int)] = categoryKeywords.compactMap { category, keywords in
            let positions = keywords.compactMap { keyword -> Int? in
                guard let range = text.range(of: keyword) else { return nil }
                return text.distance(from: text.startIndex, to: range.lowerBound)
            }
            guard let earliest = positions.min() else { return nil }
            return (category, earliest)
        }

        var ordered = hits.sorted { $0.1 < $1.1 }.map(\.0)

        // Nearly everyone cares about these even when they don't say so, and a
        // one-item rating row looks broken. Top up rather than pad with noise.
        for fallback in [RatingCategory.weather, .cost, .food] where ordered.count < 4 {
            if !ordered.contains(fallback) { ordered.append(fallback) }
        }
        return Array(ordered.prefix(6))
    }

    // MARK: - Climate

    private static func climate(in text: String) -> DestinationTraits.Climate? {
        let cold = ["cold", "snow", "winter", "arctic", "aurora", "northern lights", "ski", "crisp", "cool"]
        let warm = ["warm", "hot", "sun", "sunny", "mediterranean", "beach", "swim", "tan", "dry heat"]
        let tropical = ["tropical", "jungle", "rainforest", "humid", "palm", "reef", "monsoon"]

        if tropical.contains(where: text.contains) { return .tropical }
        let coldScore = cold.filter(text.contains).count
        let warmScore = warm.filter(text.contains).count
        if coldScore > warmScore, coldScore > 0 { return .cold }
        if warmScore > coldScore, warmScore > 0 { return .warm }
        return nil
    }

    // MARK: - Terrain

    private static let terrainKeywords: [(DestinationTraits.Terrain, [String])] = [
        (.mountains, ["mountain", "mountains", "alpine", "peaks", "summit", "fjord", "cliffs", "cliff"]),
        (.beaches, ["beach", "beaches", "sand", "seaside", "swim"]),
        (.coast, ["coast", "coastal", "coastline", "sea", "ocean", "shore", "cliffs"]),
        (.city, ["city", "cities", "urban", "town", "downtown", "neighbourhood", "neighborhood"]),
        (.islands, ["island", "islands", "archipelago"]),
        (.desert, ["desert", "dunes", "arid"]),
        (.forest, ["forest", "woods", "jungle", "rainforest", "trees"]),
        (.lakes, ["lake", "lakes"]),
        (.volcanic, ["volcano", "volcanic", "crater", "caldera", "lava", "geothermal"]),
        (.countryside, ["countryside", "rural", "villages", "farmland", "vineyard"]),
    ]

    private static func terrain(in text: String) -> Set<DestinationTraits.Terrain> {
        Set(terrainKeywords.compactMap { terrain, keywords in
            keywords.contains(where: text.contains) ? terrain : nil
        })
    }

    // MARK: - Region

    private static let regionKeywords: [(DestinationTraits.Region, [String])] = [
        (.northernEurope, ["scandinavia", "nordic", "norway", "iceland", "sweden", "finland", "denmark", "faroe", "northern europe"]),
        (.southernEurope, ["mediterranean", "italy", "spain", "portugal", "greece", "southern europe", "italian", "greek", "portuguese", "spanish"]),
        (.easternEurope, ["balkans", "eastern europe", "montenegro", "croatia", "georgia", "albania", "romania"]),
        (.centralEurope, ["alps", "slovenia", "austria", "switzerland", "central europe", "germany"]),
        (.northAmerica, ["usa", "united states", "canada", "north america", "california", "alaska"]),
        (.latinAmerica, ["mexico", "peru", "chile", "argentina", "patagonia", "colombia", "brazil", "south america", "latin america", "central america"]),
        (.asia, ["japan", "japanese", "vietnam", "thailand", "sri lanka", "taiwan", "korea", "asia", "indonesia", "nepal"]),
        (.africa, ["morocco", "namibia", "kenya", "tanzania", "south africa", "africa", "egypt"]),
        (.oceania, ["new zealand", "australia", "oceania", "fiji"]),
        (.middleEast, ["jordan", "oman", "turkey", "middle east", "israel"]),
    ]

    private static func regions(in text: String) -> Set<DestinationTraits.Region> {
        Set(regionKeywords.compactMap { region, keywords in
            keywords.contains(where: text.contains) ? region : nil
        })
    }

    private static func namedPlaces(in text: String) -> [String] {
        regionKeywords.flatMap(\.1).filter(text.contains)
    }

    // MARK: - Place candidates
    //
    // Anything in the prompt that might be a real place, to be resolved against
    // Wikivoyage. Two passes, because people write both "Indonesia" and
    // "somewhere in indonesia".

    /// Words that get capitalised at the start of a sentence or out of habit,
    /// and would otherwise be sent off to the geocoder.
    private static let notPlaces: Set<String> = [
        "i", "we", "id", "im", "somewhere", "anywhere", "warm", "cold", "cheap",
        "beach", "beaches", "mountains", "hiking", "food", "great", "want", "like",
        "looking", "trip", "days", "day", "week", "weeks", "month", "please", "the",
        "a", "an", "and", "or", "but", "with", "without", "for", "from", "to", "in",
        "on", "at", "my", "our", "me", "us", "would", "love", "need", "find", "show",
        "ten", "two", "three", "four", "five", "six", "seven", "eight", "nine",
    ]

    /// Country names only, used by the discovery layer to reject a candidate
    /// that names a country other than the one being asked about.
    static let knownCountries: Set<String> = [
        "afghanistan", "albania", "algeria", "angola", "argentina", "armenia",
        "australia", "austria", "azerbaijan", "bangladesh", "belarus", "belgium",
        "belize", "bhutan", "bolivia", "botswana", "brazil", "brunei", "bulgaria",
        "cambodia", "cameroon", "canada", "chile", "china", "colombia", "costa rica",
        "croatia", "cuba", "cyprus", "czechia", "denmark", "ecuador", "egypt",
        "estonia", "ethiopia", "fiji", "finland", "france", "germany", "ghana",
        "greece", "guatemala", "honduras", "hungary", "iceland", "india", "indonesia",
        "iran", "iraq", "ireland", "israel", "italy", "jamaica", "japan", "jordan",
        "kazakhstan", "kenya", "kuwait", "kyrgyzstan", "laos", "latvia", "lebanon",
        "lithuania", "luxembourg", "madagascar", "malawi", "malaysia", "maldives",
        "mali", "malta", "mexico", "moldova", "mongolia", "montenegro", "morocco",
        "mozambique", "myanmar", "namibia", "nepal", "netherlands", "new zealand",
        "nicaragua", "nigeria", "norway", "oman", "pakistan", "panama", "paraguay",
        "peru", "philippines", "poland", "portugal", "qatar", "romania", "russia",
        "rwanda", "saudi arabia", "senegal", "serbia", "singapore", "slovakia",
        "slovenia", "south africa", "south korea", "spain", "sri lanka", "sudan",
        "sweden", "switzerland", "syria", "taiwan", "tanzania", "thailand",
        "tunisia", "turkey", "uganda", "ukraine", "united arab emirates",
        "united kingdom", "united states", "uruguay", "uzbekistan", "venezuela",
        "vietnam", "zambia", "zimbabwe",
    ]

    /// Lower-cased names we accept even without capitalisation, because people
    /// type prompts in all lowercase and a place name is the single most
    /// important thing to get right.
    private static let commonPlaceNames: Set<String> = [
        "afghanistan", "albania", "algeria", "andorra", "angola", "argentina", "armenia",
        "australia", "austria", "azerbaijan", "bahamas", "bahrain", "bangladesh", "barbados",
        "belarus", "belgium", "belize", "benin", "bhutan", "bolivia", "bosnia", "botswana",
        "brazil", "brunei", "bulgaria", "cambodia", "cameroon", "canada", "chile", "china",
        "colombia", "costa rica", "croatia", "cuba", "cyprus", "czechia", "denmark",
        "dominican republic", "ecuador", "egypt", "el salvador", "estonia", "ethiopia",
        "fiji", "finland", "france", "gabon", "gambia", "georgia", "germany", "ghana",
        "greece", "greenland", "guatemala", "guyana", "haiti", "honduras", "hungary",
        "iceland", "india", "indonesia", "iran", "iraq", "ireland", "israel", "italy",
        "jamaica", "japan", "jordan", "kazakhstan", "kenya", "kosovo", "kuwait", "kyrgyzstan",
        "laos", "latvia", "lebanon", "lesotho", "liberia", "libya", "liechtenstein",
        "lithuania", "luxembourg", "madagascar", "malawi", "malaysia", "maldives", "mali",
        "malta", "mauritius", "mexico", "moldova", "monaco", "mongolia", "montenegro",
        "morocco", "mozambique", "myanmar", "namibia", "nepal", "netherlands", "new zealand",
        "nicaragua", "nigeria", "north macedonia", "norway", "oman", "pakistan", "panama",
        "papua new guinea", "paraguay", "peru", "philippines", "poland", "portugal", "qatar",
        "romania", "rwanda", "samoa", "saudi arabia", "senegal", "serbia", "seychelles",
        "singapore", "slovakia", "slovenia", "somalia", "south africa", "south korea",
        "spain", "sri lanka", "sudan", "suriname", "sweden", "switzerland", "syria",
        "taiwan", "tajikistan", "tanzania", "thailand", "tunisia", "turkey", "turkmenistan",
        "uganda", "ukraine", "united arab emirates", "united kingdom", "uruguay", "uzbekistan",
        "vanuatu", "venezuela", "vietnam", "yemen", "zambia", "zimbabwe",
        // Regions and sub-national areas people name as destinations.
        "bali", "patagonia", "scandinavia", "the balkans", "balkans", "tuscany", "andalusia",
        "provence", "bavaria", "the alps", "alps", "himalayas", "amazon", "sahara",
        "caribbean", "polynesia", "corsica", "sardinia", "sicily", "crete", "azores",
        "canary islands", "hokkaido", "okinawa", "kerala", "rajasthan", "yucatan",
        "california", "alaska", "hawaii", "quebec", "queensland", "tasmania", "lapland",
        "faroe islands", "lofoten", "svalbard", "zanzibar", "madeira", "algarve",
        "dolomites", "pyrenees", "cotswolds", "highlands", "scotland", "wales", "england",
        "sicily", "puglia", "catalonia", "basque country", "normandy", "brittany",
    ]

    /// Everything in the prompt that could be a place, best guess first.
    ///
    /// Deliberately loose. The caller resolves each against Wikivoyage and
    /// discards whatever doesn't come back as somewhere real, so a false
    /// positive here costs one request rather than a wrong answer.
    static func placeCandidates(in prompt: String) -> [String] {
        var found: [String] = []
        let lower = prompt.lowercased()

        // Longest first, so "new zealand" wins over "zealand".
        for name in commonPlaceNames.sorted(by: { $0.count > $1.count }) {
            guard lower.contains(name) else { continue }
            if found.contains(where: { $0.lowercased().contains(name) }) { continue }
            found.append(name)
        }

        // Runs of capitalised words, which catch everything not in the list.
        let words = prompt.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "." || $0 == "\n" })
        var run: [String] = []
        func flush() {
            guard !run.isEmpty else { return }
            let phrase = run.joined(separator: " ")
            if !found.contains(where: { $0.caseInsensitiveCompare(phrase) == .orderedSame }) {
                found.append(phrase)
            }
            run = []
        }
        for (index, raw) in words.enumerated() {
            let word = raw.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            let isCapitalised = word.first?.isUppercase == true && word.count > 2
            // Skip the first word: almost every prompt starts capitalised.
            let plausible = isCapitalised && index > 0 && !notPlaces.contains(word.lowercased())
            if plausible { run.append(word) } else { flush() }
        }
        flush()

        return Array(found.prefix(3))
    }

    // MARK: - Budget

    /// Handles "$120 a day", "under 100 a day", "120 usd per day", "cheap".
    private static func dailyBudget(in text: String) -> Int? {
        let patterns = [
            #"\$\s?(\d{2,4})"#,
            #"under\s+(\d{2,4})"#,
            #"below\s+(\d{2,4})"#,
            #"(\d{2,4})\s?(?:usd|dollars|eur|euros)"#,
        ]
        for pattern in patterns {
            guard let range = text.range(of: pattern, options: .regularExpression) else { continue }
            let digits = text[range].filter(\.isNumber)
            if let value = Int(digits), value >= 20 { return value }
        }
        // Soft signals, only used as a ceiling when no number was given.
        if ["cheap", "budget", "affordable", "shoestring"].contains(where: text.contains) { return 110 }
        return nil
    }

    // MARK: - Duration

    private static let spelledNumbers: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fourteen": 14,
    ]

    private static func durationDays(in text: String) -> Int? {
        if text.contains("weekend") { return 3 }
        if text.contains("fortnight") { return 14 }

        if let range = text.range(of: #"(\d{1,2})\s?(?:-|\s)?(?:day|days|night|nights)"#, options: .regularExpression) {
            let digits = text[range].prefix(while: { !$0.isLetter }).filter(\.isNumber)
            if let value = Int(digits), (1...60).contains(value) { return value }
        }
        for (word, value) in spelledNumbers {
            if text.contains("\(word) day") || text.contains("\(word) night") { return value }
        }
        if let range = text.range(of: #"(\d{1,2})\s?weeks?"#, options: .regularExpression) {
            let digits = text[range].filter(\.isNumber)
            if let value = Int(digits), (1...8).contains(value) { return value * 7 }
        }
        if text.contains("a week") || text.contains("one week") { return 7 }
        if text.contains("two weeks") { return 14 }
        return nil
    }

    // MARK: - Crowds

    private static func mentionsAvoidingCrowds(in text: String) -> Bool {
        let signals = [
            "hardly anyone", "no crowds", "without the crowds", "not overrun", "off the beaten",
            "quiet", "remote", "empty", "few people", "nobody", "uncrowded", "less touristy",
            "not touristy", "avoid the crowds", "solitude",
        ]
        return signals.contains(where: text.contains)
    }
}
