import Foundation

/// The pool of places the planner ranks against a prompt.
///
/// This is a fixture standing in for the Claude API, and the reason it is a
/// *catalog* rather than a fixed list of six is that page 2 has to actually
/// respond to what someone typed. Ranking twelve real places by parsed criteria
/// produces genuinely different answers for "cold cliffs, nobody around" and
/// "warm, walkable, cheap food", which a static list cannot.
///
/// Rating reasons are deliberately the unflattering kind. A catalog full of
/// "stunning" and "charming" would make the UI look like it works when it
/// doesn't.
enum DestinationCatalog {

    struct Entry: Identifiable, Sendable {
        var destination: Destination
        var traits: DestinationTraits
        /// Real, named places within the destination. These are what pages 4
        /// and 5 hang photographs off, so they carry Wikipedia titles wherever
        /// an article exists.
        var stops: [ItineraryItem]

        var id: String { destination.id }
    }

    static let all: [Entry] = [
        faroeIslands, lofoten, patagonia, saoMiguel, kumanoKodo, slovenia,
        kazbegi, kotor, lisbon, naxos, oaxaca, sriLanka,
    ]

    static func entry(for destinationID: String) -> Entry? {
        all.first { $0.id == destinationID }
    }

    static func stops(for destinationID: String) -> [ItineraryItem] {
        entry(for: destinationID)?.stops ?? []
    }

    // MARK: - Construction helpers

    private static func rating(_ category: RatingCategory, _ stars: Double, _ reason: String) -> CategoryRating {
        CategoryRating(category: category, stars: stars, reason: reason)
    }

    private static func stop(
        _ id: String,
        _ kind: ItineraryItemKind,
        _ title: String,
        _ detail: String,
        place: String,
        wiki: String? = nil,
        placeKind: PlaceKind = .landmark,
        country: String,
        time: TimeOfDay? = nil,
        minutes: Int? = nil
    ) -> ItineraryItem {
        ItineraryItem(
            id: id,
            kind: kind,
            title: title,
            detail: detail,
            timeOfDay: time,
            durationMinutes: minutes,
            place: PlaceRef(
                name: place,
                kind: placeKind,
                country: country,
                externalIDs: ExternalPlaceIDs(wikipediaTitle: wiki ?? place)
            )
        )
    }

    // MARK: - Northern Europe

    static let faroeIslands = Entry(
        destination: Destination(
            id: "faroe-islands",
            place: PlaceRef(
                name: "Faroe Islands",
                kind: .region,
                adminArea: "Streymoy & Vágar",
                country: "Faroe Islands",
                coordinate: Coordinate(62.0, -6.79),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q4628", wikipediaTitle: "Faroe Islands")
            ),
            headline: "Cliffs, sideways rain, and eleven people on the trail",
            summary: """
            Eighteen islands of grass-topped basalt in the North Atlantic, connected by \
            sub-sea tunnels and single-lane roads with passing places. Weather moves through \
            in twenty-minute cycles. Hiking is largely unfenced and often crosses private \
            land, which is why several of the best-known routes now charge a fee.
            """,
            ratings: [
                rating(.hiking, 5, "Trælanípan and Kallur lighthouse are both under two hours, both unfenced clifftop. Sørvágsvatn charges DKK 200 and needs booking in summer."),
                rating(.solitude, 4.5, "Outside Tórshavn you will regularly be the only car on the road. Gásadalur is the exception; coach tours arrive around 11am."),
                rating(.nature, 5, "Seabird colonies, sea stacks and waterfalls that blow back uphill in a gale. Very little of it is fenced or interpreted."),
                rating(.weather, 1.5, "Roughly 300 days of rain a year. July averages 13°C. Fog cancels the Mykines ferry with no notice, sometimes three days running."),
                rating(.cost, 2, "Danish-level prices with island freight on top. Basic dinner 250 to 350 DKK; car hire is mandatory at around 600 DKK a day."),
                rating(.food, 3.5, "Two Michelin-starred restaurants and very little in between. Outside Tórshavn, expect the petrol station."),
                rating(.accessibility, 2, "Tórshavn's centre is walkable but steep. Most viewpoints need unpaved, uneven approaches with no handrails."),
                rating(.culture, 3, "Turf-roofed churches, a living Faroese language and a strong music scene, but almost no museums worth a rainy afternoon."),
            ],
            bestTimeToVisit: "Late May to early July, for the longest light and before the August ferry queues",
            budget: BudgetBand(low: 180, high: 290),
            caveat: "The Mykines ferry is the single point of failure for most itineraries. Build a spare day around it."
        ),
        traits: DestinationTraits(
            climate: .cold,
            terrain: [.coast, .mountains, .islands],
            region: .northernEurope,
            crowding: 2,
            idealDays: 5...8
        ),
        stops: [
            stop("faroe-1", .transit, "Land at Vágar and pick up the car", "The hire desks close before the last flight lands. Confirm your pickup window.", place: "Vágar Airport", wiki: "Vágar Airport", placeKind: .transitHub, country: "Faroe Islands", time: .afternoon, minutes: 60),
            stop("faroe-2", .lodging, "Base yourself in Tórshavn", "Small enough to walk, central enough to reach either end of the islands in ninety minutes.", place: "Tórshavn", wiki: "Tórshavn", placeKind: .city, country: "Faroe Islands", time: .evening),
            stop("faroe-3", .sight, "Gásadalur waterfall before the coaches", "Múlafossur drops straight into the sea below the village. Be there before 10am or share it.", place: "Gásadalur", wiki: "Gásadalur", placeKind: .naturalFeature, country: "Faroe Islands", time: .earlyMorning, minutes: 90),
            stop("faroe-4", .hike, "Trælanípan and the lake above the ocean", "Sørvágsvatn appears to hang above the Atlantic. Two hours return, boggy, fully exposed.", place: "Sørvágsvatn", wiki: "Sørvágsvatn", placeKind: .trail, country: "Faroe Islands", time: .morning, minutes: 150),
            stop("faroe-5", .sight, "Saksun and the tidal lagoon", "A turf-roofed farm above a lagoon that empties completely at low tide. Check the tide table first.", place: "Saksun", wiki: "Saksun", placeKind: .naturalFeature, country: "Faroe Islands", time: .afternoon, minutes: 120),
            stop("faroe-6", .meal, "Dinner at Barbara Fish House", "Old timber house in Tórshavn, mostly langoustine and cod. Book several days ahead.", place: "Tórshavn", wiki: "Tórshavn", placeKind: .restaurant, country: "Faroe Islands", time: .evening, minutes: 120),
        ]
    )

    static let lofoten = Entry(
        destination: Destination(
            id: "lofoten",
            place: PlaceRef(
                name: "Lofoten",
                kind: .region,
                adminArea: "Nordland",
                country: "Norway",
                coordinate: Coordinate(68.15, 13.61),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q205128", wikipediaTitle: "Lofoten")
            ),
            headline: "Granite straight out of the sea, and a car park problem",
            summary: """
            An archipelago above the Arctic Circle where 1,000m peaks rise directly from the \
            water. One road, the E10, threads the whole chain. Midnight sun from late May to \
            mid-July; the same beaches are dark and frozen by November.
            """,
            ratings: [
                rating(.hiking, 5, "Reinebringen's 1,566 stone steps are the famous one. Ryten and Munkebu are better and quieter. Steep, rocky, slick in rain."),
                rating(.nature, 5, "Arctic light on granite, white-sand beaches at 68 degrees north, and orca in the fjords in winter."),
                rating(.solitude, 2.5, "Reine and Hamnøy are busy 9am to sunset in summer and roadside parking fills by 8am. Ten minutes off the E10 it empties fast."),
                rating(.weather, 2, "Milder than the latitude suggests, around 15°C in July, but wet and wind-exposed. Multi-day storms are normal outside high summer."),
                rating(.cost, 2, "Norwegian prices. Rorbuer cabins run NOK 2,000 to 3,500 a night in July and sell out months ahead."),
                rating(.food, 3, "Excellent cod and king crab, thin selection otherwise. Many village kitchens close by 9pm."),
                rating(.accessibility, 2.5, "Viewpoints are largely roadside and reachable, but the trails are not. No graded paths on the popular ascents."),
                rating(.skiing, 4, "Ski touring from sea level to summit between February and April, with genuine avalanche terrain and few patrolled options."),
            ],
            bestTimeToVisit: "Early June, or February for aurora with real winter conditions",
            budget: BudgetBand(low: 200, high: 340),
            caveat: "Reinebringen is a stone staircase up a gully with no view for the first hour. Photos never show the queue on it."
        ),
        traits: DestinationTraits(
            climate: .cold,
            terrain: [.coast, .mountains, .islands, .beaches],
            region: .northernEurope,
            crowding: 3,
            idealDays: 5...9
        ),
        stops: [
            stop("lofoten-1", .transit, "Fly to Svolvær and collect the car", "The E10 is the only road through. Nothing here works without a vehicle.", place: "Svolvær", wiki: "Svolvær", placeKind: .transitHub, country: "Norway", time: .afternoon, minutes: 60),
            stop("lofoten-2", .lodging, "A rorbu in Reine", "Converted fishermen's cabins over the water. The view is the reason the village is on every list.", place: "Reine", wiki: "Reine", placeKind: .lodging, country: "Norway", time: .evening),
            stop("lofoten-3", .hike, "Ryten, for the view everyone thinks is Reinebringen", "Three hours return above Kvalvika beach, and a fraction of the traffic.", place: "Kvalvika", wiki: "Kvalvika", placeKind: .trail, country: "Norway", time: .morning, minutes: 210),
            stop("lofoten-4", .neighborhood, "Nusfjord, the preserved fishing village", "One of the oldest intact fishing settlements in Norway. Small entrance fee, worth it out of season.", place: "Nusfjord", wiki: "Nusfjord", placeKind: .neighborhood, country: "Norway", time: .afternoon, minutes: 120),
            stop("lofoten-5", .beach, "Haukland and Uttakleiv", "White sand and turquoise water at Arctic temperatures. Swimming is a dare, not a plan.", place: "Haukland Beach", wiki: "Haukland", placeKind: .beach, country: "Norway", time: .afternoon, minutes: 120),
            stop("lofoten-6", .neighborhood, "Henningsvær on the way back", "A village strung across islets, with the football pitch you have seen from the air.", place: "Henningsvær", wiki: "Henningsvær", placeKind: .neighborhood, country: "Norway", time: .evening, minutes: 150),
        ]
    )

    // MARK: - Latin America

    static let patagonia = Entry(
        destination: Destination(
            id: "patagonia",
            place: PlaceRef(
                name: "Patagonia",
                kind: .region,
                adminArea: "Magallanes & Santa Cruz",
                country: "Chile and Argentina",
                coordinate: Coordinate(-50.94, -73.41),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Torres del Paine National Park")
            ),
            headline: "Wind that knocks you over, and granite towers worth it",
            summary: """
            The southern end of the Andes, split across two countries. Torres del Paine on the \
            Chilean side, El Chaltén and Fitz Roy on the Argentine. Everything is a long drive \
            or a long bus from everything else, and the wind is a genuine planning factor.
            """,
            ratings: [
                rating(.hiking, 5, "The W trek is four to five days hut to hut. Laguna de los Tres out of El Chaltén is the best single day, ten hours return."),
                rating(.solitude, 4, "Vast once you are an hour from a trailhead, though the Torres base and Fitz Roy viewpoint are busy at sunrise."),
                rating(.nature, 5, "Glaciers calving into lakes, condors, guanaco, and the towers themselves. Very little of it is developed."),
                rating(.weather, 1.5, "Four seasons a day and sustained 80 km/h wind is normal in summer. Trails close outright when it gusts."),
                rating(.cost, 2, "Refugios inside Torres del Paine run USD 80 to 200 a night and book out in August for the following January."),
                rating(.food, 2.5, "Lamb, empanadas and not much else outside Puerto Natales and El Calafate. Self-cater on the trek."),
                rating(.accessibility, 1.5, "The park roads and a few miradors are reachable, but the trekking is unmaintained rock and river crossings."),
            ],
            bestTimeToVisit: "November to early December, or March, avoiding the January wind and crowds",
            budget: BudgetBand(low: 120, high: 250),
            caveat: "Refugio beds on the W sell out roughly six months ahead. Without them the trek is not possible; camping is also booked."
        ),
        traits: DestinationTraits(
            climate: .cold,
            terrain: [.mountains, .lakes, .countryside],
            region: .latinAmerica,
            crowding: 2,
            idealDays: 8...14
        ),
        stops: [
            stop("pat-1", .transit, "Fly to Punta Arenas, bus to Puerto Natales", "Three hours north. The last town with a supermarket worth the name.", place: "Puerto Natales", wiki: "Puerto Natales", placeKind: .city, country: "Chile", time: .afternoon, minutes: 240),
            stop("pat-2", .hike, "Base of the Towers", "Nine hours return, the last hour up a boulder field. Start at 6am to reach the lake before the cloud sits down.", place: "Torres del Paine National Park", wiki: "Torres del Paine National Park", placeKind: .trail, country: "Chile", time: .earlyMorning, minutes: 540),
            stop("pat-3", .sight, "Grey Glacier", "A catamaran runs to the face. The scale only registers when a piece the size of a house comes off.", place: "Grey Glacier", wiki: "Grey Glacier", placeKind: .naturalFeature, country: "Chile", time: .afternoon, minutes: 180),
            stop("pat-4", .transit, "Cross to El Chaltén", "Border crossing plus five hours of bus. It eats a full day, so do not plan anything else.", place: "El Chaltén", wiki: "El Chaltén", placeKind: .city, country: "Argentina", time: .midday, minutes: 420),
            stop("pat-5", .hike, "Laguna de los Tres under Fitz Roy", "Ten hours return with a brutal final kilometre. The lake sits directly beneath the spire.", place: "Mount Fitz Roy", wiki: "Cerro Chaltén", placeKind: .trail, country: "Argentina", time: .earlyMorning, minutes: 600),
            stop("pat-6", .sight, "Perito Moreno Glacier", "Boardwalks face a 70m ice wall that calves continuously. The one thing here that is genuinely accessible.", place: "Perito Moreno Glacier", wiki: "Perito Moreno Glacier", placeKind: .naturalFeature, country: "Argentina", time: .morning, minutes: 300),
        ]
    )

    static let oaxaca = Entry(
        destination: Destination(
            id: "oaxaca",
            place: PlaceRef(
                name: "Oaxaca de Juárez",
                kind: .city,
                adminArea: "Oaxaca",
                country: "Mexico",
                coordinate: Coordinate(17.06, -96.72),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q81103", wikipediaTitle: "Oaxaca City")
            ),
            headline: "Cochineal-painted walls, mezcal, and a city that eats late",
            summary: """
            A colonial grid at 1,550m in the Sierra Madre del Sur, with the strongest regional \
            food culture in Mexico and an unusually intact craft economy. Monte Albán sits on a \
            flattened ridge forty minutes away.
            """,
            ratings: [
                rating(.food, 5, "Seven moles, tlayudas from the Mercado 20 de Noviembre grill hall, and a mezcal scene with real depth. Reason enough to go."),
                rating(.culture, 4.5, "Zapotec sites, active weaving and pottery villages, and some of the best contemporary art in Mexico."),
                rating(.cost, 4.5, "Excellent value. Boutique rooms USD 60 to 120, market meals under USD 5, tasting-menu dinners around USD 40."),
                rating(.walkability, 4, "The Centro is a flat grid and you will not need a car for days at a time."),
                rating(.nightlife, 4, "Mezcalerías rather than clubs, busy until 2am, concentrated within a few walkable blocks."),
                rating(.weather, 4.5, "Dry season November to April is close to perfect: 26°C days, cool nights. June to September brings hard afternoon rain."),
                rating(.hiking, 2.5, "Hierve el Agua and the Pueblos Mancomunados have decent trails, but both are day trips of one to three hours each way."),
                rating(.accessibility, 3, "Flat centre, but narrow high-kerbed pavements and frequent street closures. Monte Albán is unpaved and steep."),
                rating(.solitude, 3, "Busy but not crowded outside Día de Muertos and Guelaguetza, when the city roughly doubles and rooms triple."),
            ],
            bestTimeToVisit: "November to March, avoiding the last week of October unless you want Día de Muertos",
            budget: BudgetBand(low: 60, high: 130),
            caveat: "Altitude plus mezcal catches people out on night one. The Centro is also genuinely loud until well past midnight."
        ),
        traits: DestinationTraits(
            climate: .warm,
            terrain: [.city, .countryside, .mountains],
            region: .latinAmerica,
            crowding: 3,
            idealDays: 4...7
        ),
        stops: [
            stop("oax-1", .lodging, "Check in around Santo Domingo", "Everything worth walking to is within about fifteen minutes of the church.", place: "Santo Domingo de Guzmán, Oaxaca", wiki: "Templo de Santo Domingo de Guzmán (Oaxaca)", placeKind: .lodging, country: "Mexico", time: .afternoon),
            stop("oax-2", .meal, "Grill hall at Mercado 20 de Noviembre", "Pick your meat at the counter, they cook it in front of you, you eat at a shared bench in the smoke.", place: "Mercado 20 de Noviembre", wiki: "Oaxaca City", placeKind: .restaurant, country: "Mexico", time: .midday, minutes: 90),
            stop("oax-3", .sight, "Monte Albán", "A Zapotec capital on a levelled ridge with the whole valley below. Go at opening, there is no shade.", place: "Monte Albán", wiki: "Monte Albán", placeKind: .landmark, country: "Mexico", time: .earlyMorning, minutes: 210),
            stop("oax-4", .activity, "Weaving workshops at Teotitlán del Valle", "Natural dye demonstrations that are genuinely not a sales pitch. Cochineal on the wall comes from here.", place: "Teotitlán del Valle", wiki: "Teotitlán del Valle", placeKind: .venue, country: "Mexico", time: .morning, minutes: 180),
            stop("oax-5", .sight, "Hierve el Agua", "Mineral terraces that look like a frozen waterfall. Two hours each way and often crowded by noon.", place: "Hierve el Agua", wiki: "Hierve el Agua", placeKind: .naturalFeature, country: "Mexico", time: .morning, minutes: 360),
            stop("oax-6", .nightlife, "Mezcalerías off Calle Reforma", "Flights of espadín and tobalá with someone explaining what you are drinking. Busy until late.", place: "Oaxaca City", wiki: "Oaxaca City", placeKind: .venue, country: "Mexico", time: .night, minutes: 150),
        ]
    )

    // MARK: - Southern Europe

    static let saoMiguel = Entry(
        destination: Destination(
            id: "sao-miguel",
            place: PlaceRef(
                name: "São Miguel",
                kind: .region,
                adminArea: "Azores",
                country: "Portugal",
                coordinate: Coordinate(37.78, -25.5),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q207158", wikipediaTitle: "São Miguel Island")
            ),
            headline: "Crater lakes, hot springs, and cloud that sits on the rim all day",
            summary: """
            The largest Azorean island: volcanic calderas, hydrangea-lined roads, and thermal \
            pools at Furnas. Green year-round because it rains year-round. Two and a half hours \
            from Lisbon.
            """,
            ratings: [
                rating(.hiking, 4, "Sete Cidades rim, Lagoa do Fogo and the Faial da Terra waterfall walk are all well marked. Muddy most of the year."),
                rating(.nature, 4.5, "Calderas, crater lakes and geothermal ground, on an island small enough to cross in ninety minutes."),
                rating(.wellness, 4.5, "Iron-red thermal pools at Furnas and Poça da Dona Beija, open late and barely developed."),
                rating(.cost, 4, "The most affordable Atlantic island option. Guesthouses EUR 60 to 110, dinner around EUR 20, car hire from EUR 35 a day."),
                rating(.food, 4, "Cozido cooked in volcanic steam at Furnas, very good cheese and beef, cheap fresh fish. Limited range outside Ponta Delgada."),
                rating(.weather, 3, "Mild, 14 to 25°C, but the calderas make their own cloud. Plan on one day in three at Sete Cidades being whiteout."),
                rating(.solitude, 3, "Miradouro da Boca do Inferno is shoulder to shoulder at sunrise. Most other trailheads have under a dozen cars."),
                rating(.accessibility, 3, "Main viewpoints have paved parking and short level approaches. Thermal pools involve steps and uneven wet stone."),
            ],
            bestTimeToVisit: "May to June, or September, before and after the August domestic rush",
            budget: BudgetBand(low: 90, high: 160),
            caveat: "The iconic Sete Cidades shot needs a clear rim, which happens maybe one morning in three. Give it two attempts or skip it."
        ),
        traits: DestinationTraits(
            climate: .temperate,
            terrain: [.islands, .volcanic, .coast, .lakes],
            region: .southernEurope,
            crowding: 2,
            idealDays: 5...8
        ),
        stops: [
            stop("azo-1", .lodging, "Base in Ponta Delgada", "The only town with range. Everything on the island is inside a ninety minute drive.", place: "Ponta Delgada", wiki: "Ponta Delgada", placeKind: .city, country: "Portugal", time: .afternoon),
            stop("azo-2", .sight, "Sete Cidades from the rim", "Two lakes in one caldera, one green and one blue. Check the webcam before committing the morning.", place: "Sete Cidades", wiki: "Sete Cidades (Azores)", placeKind: .naturalFeature, country: "Portugal", time: .earlyMorning, minutes: 180),
            stop("azo-3", .hike, "Lagoa do Fogo descent", "Down to a crater lake with no road access. Ninety minutes down, rather longer back up.", place: "Lagoa do Fogo", wiki: "Lagoa do Fogo", placeKind: .trail, country: "Portugal", time: .morning, minutes: 240),
            stop("azo-4", .meal, "Cozido das Furnas", "Beef, pork and vegetables buried in volcanic ground for six hours. Order the day before.", place: "Furnas", wiki: "Furnas", placeKind: .restaurant, country: "Portugal", time: .midday, minutes: 120),
            stop("azo-5", .rest, "Poça da Dona Beija after dark", "Thermal pools open until 11pm, lit and mostly empty late. The iron stains swimwear permanently.", place: "Poça da Dona Beija", wiki: "Furnas", placeKind: .venue, country: "Portugal", time: .night, minutes: 120),
            stop("azo-6", .activity, "Tea at Gorreana", "The only tea plantation in Europe, working since 1883. Free to walk through the rows.", place: "Gorreana", wiki: "Gorreana", placeKind: .venue, country: "Portugal", time: .afternoon, minutes: 90),
        ]
    )

    static let lisbon = Entry(
        destination: Destination(
            id: "lisbon",
            place: PlaceRef(
                name: "Lisbon",
                kind: .city,
                adminArea: "Lisboa",
                country: "Portugal",
                coordinate: Coordinate(38.72, -9.14),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Lisbon")
            ),
            headline: "Seven hills, cheap wine, and more people than there were",
            summary: """
            A river city of tiled facades and tram lines, warm from April to October, with day \
            trips to Sintra and the Atlantic coast inside an hour. Also the most visited it has \
            ever been, and it shows in the centre.
            """,
            ratings: [
                rating(.food, 4.5, "Tinned fish and grilled sardines at the cheap end, several genuinely serious kitchens at the top, pastéis everywhere in between."),
                rating(.nightlife, 4.5, "Bairro Alto spills into the street until 2am, Cais do Sodré goes later. Loud, cheap, and hard to avoid if you sleep nearby."),
                rating(.walkability, 3.5, "Walkable in principle, but it is seven hills of polished limestone that turns lethal in rain. The funiculars exist for a reason."),
                rating(.cost, 4, "Still good value for western Europe. Rooms EUR 90 to 160, a full dinner with wine around EUR 30."),
                rating(.culture, 4, "Azulejo tilework, the Gulbenkian, and fado that is worth hearing in a small room rather than a dinner show."),
                rating(.weather, 4.5, "Dry and 25 to 30°C from June to September, mild and bright through winter. One of the sunniest capitals in Europe."),
                rating(.solitude, 1.5, "Alfama and Belém are shoulder to shoulder from mid-morning. Tram 28 is effectively a queue with a view."),
                rating(.accessibility, 2.5, "Steep, cobbled and often stepped. The riverfront and Parque das Nações are the flat exceptions."),
                rating(.beaches, 3.5, "Carcavelos and Guincho are 30 to 45 minutes by train. Atlantic water, so cold and often windy."),
            ],
            bestTimeToVisit: "April to early June, or late September into October",
            budget: BudgetBand(low: 100, high: 190),
            caveat: "Central rentals sit above bars that run until 2am on weeknights. Read the noise reviews, not the photos."
        ),
        traits: DestinationTraits(
            climate: .warm,
            terrain: [.city, .coast, .beaches],
            region: .southernEurope,
            crowding: 5,
            idealDays: 3...6
        ),
        stops: [
            stop("lis-1", .lodging, "Stay in Príncipe Real", "Uphill from the noise, ten minutes from Bairro Alto, and you can actually sleep.", place: "Príncipe Real", wiki: "Príncipe Real", placeKind: .lodging, country: "Portugal", time: .afternoon),
            stop("lis-2", .neighborhood, "Alfama on foot, early", "The oldest quarter, and the only time it is quiet is before about nine in the morning.", place: "Alfama", wiki: "Alfama", placeKind: .neighborhood, country: "Portugal", time: .earlyMorning, minutes: 150),
            stop("lis-3", .meal, "Time Out Market, or better, the market next door", "The food hall is good and rammed. The Mercado da Ribeira produce side is calmer and cheaper.", place: "Time Out Market Lisboa", wiki: "Time Out Market Lisboa", placeKind: .restaurant, country: "Portugal", time: .midday, minutes: 90),
            stop("lis-4", .sight, "Belém, tower and monastery", "Go at opening. By eleven the Jerónimos queue is an hour, and the pastéis queue is longer.", place: "Belém Tower", wiki: "Belém Tower", placeKind: .landmark, country: "Portugal", time: .morning, minutes: 210),
            stop("lis-5", .activity, "Sintra as a full day", "Pena Palace and Quinta da Regaleira. Timed tickets are mandatory and sell out days ahead in summer.", place: "Sintra", wiki: "Sintra", placeKind: .landmark, country: "Portugal", time: .morning, minutes: 480),
            stop("lis-6", .nightlife, "Fado in Alfama, then Cais do Sodré", "A small fado house first, the bars on Rua Nova do Carvalho after. It does not start until eleven.", place: "Cais do Sodré", wiki: "Cais do Sodré", placeKind: .venue, country: "Portugal", time: .night, minutes: 240),
        ]
    )

    static let naxos = Entry(
        destination: Destination(
            id: "naxos",
            place: PlaceRef(
                name: "Naxos",
                kind: .region,
                adminArea: "Cyclades",
                country: "Greece",
                coordinate: Coordinate(37.10, 25.38),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Naxos")
            ),
            headline: "The Cycladic island that still farms, with the beaches to itself",
            summary: """
            The largest Cyclade, and unusually self-sufficient: mountain villages, cheese and \
            potatoes, and a west coast of long sandy beaches. Santorini is two hours away by \
            ferry and takes almost all the traffic.
            """,
            ratings: [
                rating(.beaches, 4.5, "Plaka and Agios Prokopios run for kilometres of shallow sand, and Mikri Vigla is the wind-sports end."),
                rating(.familyFriendly, 4.5, "Shallow water, short drives, and tavernas that are entirely unbothered by children at 10pm."),
                rating(.cost, 4, "Noticeably cheaper than Santorini or Mykonos. Rooms EUR 70 to 130 in shoulder season, dinner around EUR 20."),
                rating(.food, 4, "Island cheese, potatoes with a protected designation, and grilled fish. Not refined, consistently good."),
                rating(.solitude, 3.5, "The Chora is busy in August, but the mountain villages and the south beaches stay quiet all summer."),
                rating(.weather, 4.5, "Reliably 28 to 32°C June to September. The meltemi wind blows hard in July and August, which is the catch."),
                rating(.hiking, 3, "Old marble footpaths link the Tragea villages, and Mount Zas is two hours up. Almost no shade."),
                rating(.culture, 3.5, "The Portara, Venetian towers, and half-finished marble kouroi lying where they cracked."),
                rating(.accessibility, 3, "Chora is stepped alleys, but the beach road is flat and several beaches have boardwalks."),
            ],
            bestTimeToVisit: "Late May to June, or September, when the sea is warmest and the meltemi has eased",
            budget: BudgetBand(low: 80, high: 150),
            caveat: "The meltemi can blow at gale force for three or four days straight in July, which closes the west beaches entirely."
        ),
        traits: DestinationTraits(
            climate: .warm,
            terrain: [.islands, .beaches, .coast, .countryside],
            region: .southernEurope,
            crowding: 3,
            idealDays: 5...9
        ),
        stops: [
            stop("nax-1", .transit, "Ferry in from Piraeus", "Between three and five hours depending on the boat. The slow one is half the price and twice the view.", place: "Naxos (city)", wiki: "Naxos (city)", placeKind: .transitHub, country: "Greece", time: .midday, minutes: 300),
            stop("nax-2", .sight, "The Portara at sunset", "A marble doorway to an unbuilt temple, on an islet joined by a causeway. The whole town walks out for it.", place: "Portara", wiki: "Portara", placeKind: .landmark, country: "Greece", time: .evening, minutes: 90),
            stop("nax-3", .beach, "Plaka beach", "Four kilometres of sand with organised sections at each end and nothing in the middle.", place: "Plaka, Naxos", wiki: "Naxos", placeKind: .beach, country: "Greece", time: .morning, minutes: 300),
            stop("nax-4", .neighborhood, "Halki and the Tragea villages", "Marble-paved and shaded by olive groves, with a working distillery and almost no traffic.", place: "Halki, Naxos", wiki: "Chalkeio", placeKind: .neighborhood, country: "Greece", time: .morning, minutes: 210),
            stop("nax-5", .hike, "Mount Zas", "The highest point in the Cyclades, two hours up from Filoti. Start early, there is no shade at all.", place: "Mount Zas", wiki: "Mount Zas", placeKind: .trail, country: "Greece", time: .earlyMorning, minutes: 240),
            stop("nax-6", .meal, "Dinner in Apeiranthos", "A marble village high in the mountains, cooler than the coast and largely Greek diners.", place: "Apeiranthos", wiki: "Apeiranthos", placeKind: .restaurant, country: "Greece", time: .evening, minutes: 150),
        ]
    )

    static let kotor = Entry(
        destination: Destination(
            id: "kotor",
            place: PlaceRef(
                name: "Bay of Kotor",
                kind: .region,
                locality: "Kotor",
                country: "Montenegro",
                coordinate: Coordinate(42.42, 18.77),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q193103", wikipediaTitle: "Bay of Kotor")
            ),
            headline: "A fjord-shaped bay with a Venetian old town and a cruise berth",
            summary: """
            A drowned river canyon ringed by 1,700m limestone walls, with a walled medieval town \
            at its head. The fortress stairs above Kotor climb 1,350 steps. Warm, swimmable \
            Adriatic from June through September.
            """,
            ratings: [
                rating(.cost, 4.5, "By far the best value on the Adriatic. Apartments EUR 50 to 90, dinner with wine under EUR 25, buses for a few euros."),
                rating(.culture, 4, "A walled Venetian town that is still lived in, plus Perast and the island church offshore."),
                rating(.hiking, 3.5, "The Ladder of Kotor switchbacks 900m up to Krstac with the whole bay below. Fully exposed, unwalkable after 10am in July."),
                rating(.weather, 4, "Hot dry summers around 30°C. The bay walls trap heat and hold humidity, so August nights stay uncomfortable."),
                rating(.food, 3.5, "Grilled fish, Njeguši prosciutto, good local wine. The waterfront restaurants are tourist-priced and thoroughly average."),
                rating(.beaches, 3, "The bay is calm and swimmable but pebbly and narrow. The proper sand is an hour south at Budva."),
                rating(.solitude, 1.5, "Up to three cruise ships dock at once from May to September. The old town is impassable 11am to 4pm and nearly empty by 7pm."),
                rating(.accessibility, 2.5, "The old town is flat but entirely cobbled. The fortress and Ladder are stairs only, with no alternative route."),
            ],
            bestTimeToVisit: "Late September, when the sea is still warm and cruise season is winding down",
            budget: BudgetBand(low: 70, high: 130),
            caveat: "Check the Kotor cruise schedule before booking dates. It is the single biggest variable in how this place feels."
        ),
        traits: DestinationTraits(
            climate: .warm,
            terrain: [.coast, .mountains, .city],
            region: .easternEurope,
            crowding: 4,
            idealDays: 4...7
        ),
        stops: [
            stop("kot-1", .lodging, "Stay in Dobrota, not inside the walls", "Ten minutes along the water, half the price, and no wheeled suitcases at 6am.", place: "Dobrota", wiki: "Dobrota", placeKind: .lodging, country: "Montenegro", time: .afternoon),
            stop("kot-2", .hike, "Fortress stairs at first light", "1,350 steps to San Giovanni. Do it at 6am, both for the temperature and because the ticket booth is unmanned.", place: "Fortress of San Giovanni", wiki: "Fortifications of Kotor", placeKind: .trail, country: "Montenegro", time: .earlyMorning, minutes: 150),
            stop("kot-3", .neighborhood, "Perast and Our Lady of the Rocks", "A single street of baroque houses, and a man-made island you reach by small boat.", place: "Perast", wiki: "Perast", placeKind: .neighborhood, country: "Montenegro", time: .morning, minutes: 240),
            stop("kot-4", .activity, "Drive the Kotor serpentine to Lovćen", "Twenty-five hairpins with the whole bay opening up below. The mausoleum at the top is worth the last 461 steps.", place: "Lovćen", wiki: "Lovćen", placeKind: .naturalFeature, country: "Montenegro", time: .morning, minutes: 300),
            stop("kot-5", .meal, "Njeguši for prosciutto and cheese", "A village of smokehouses on the way back down from Lovćen. Buy some to take with you.", place: "Njeguši", wiki: "Njeguši", placeKind: .restaurant, country: "Montenegro", time: .midday, minutes: 90),
            stop("kot-6", .neighborhood, "The old town after the ships leave", "From about seven in the evening it empties out and becomes the place the photos suggest.", place: "Kotor", wiki: "Kotor", placeKind: .neighborhood, country: "Montenegro", time: .evening, minutes: 180),
        ]
    )

    // MARK: - Central and Eastern Europe

    static let slovenia = Entry(
        destination: Destination(
            id: "slovenia",
            place: PlaceRef(
                name: "Julian Alps",
                kind: .region,
                adminArea: "Upper Carniola",
                country: "Slovenia",
                coordinate: Coordinate(46.36, 13.84),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Julian Alps")
            ),
            headline: "Alpine lakes and gorges, at two thirds of the Austrian price",
            summary: """
            A compact corner of the Alps around Bled, Bohinj and Triglav National Park, with \
            turquoise rivers, wooden gorge walkways and a capital ninety minutes away. Small \
            enough to do without moving hotels.
            """,
            ratings: [
                rating(.hiking, 4.5, "Everything from the Vintgar boardwalk to a two-day Triglav ascent, all waymarked and hut-supported."),
                rating(.familyFriendly, 4.5, "Short flat walks, swimmable lakes, and a cable car up Vogel. Distances between things are tiny."),
                rating(.nature, 4.5, "The Soča river is genuinely the colour it looks in photographs, and Triglav is real high alpine terrain."),
                rating(.cost, 3.5, "Cheaper than Austria or Switzerland without feeling it. Guesthouses EUR 80 to 140, dinner around EUR 25."),
                rating(.walkability, 3.5, "Bled and Bohinj are walkable, Ljubljana's centre is car-free, but you want a car between them."),
                rating(.weather, 3.5, "Warm and settled June to September, with reliable afternoon thunderstorms in the mountains. Wet shoulder seasons."),
                rating(.solitude, 2.5, "Lake Bled is one of the busiest sights in the Alps. Bohinj, twenty minutes away, is a fraction as crowded."),
                rating(.food, 3.5, "Alpine and Italian-leaning, better than its reputation, with a serious wine scene nobody exports."),
                rating(.accessibility, 3.5, "The Bled lake path is flat and paved the whole way round, and Vintgar has a boardwalk, though with steps."),
            ],
            bestTimeToVisit: "June, or September, avoiding the August Italian and German holidays",
            budget: BudgetBand(low: 90, high: 170),
            caveat: "Bled's lake path in August is a slow-moving queue. Stay at Bohinj and visit Bled early if you want the postcard."
        ),
        traits: DestinationTraits(
            climate: .temperate,
            terrain: [.mountains, .lakes, .forest, .countryside],
            region: .centralEurope,
            crowding: 3,
            idealDays: 5...8
        ),
        stops: [
            stop("slo-1", .lodging, "Base at Lake Bohinj", "Bigger, quieter and cheaper than Bled, twenty minutes down the valley.", place: "Lake Bohinj", wiki: "Lake Bohinj", placeKind: .lodging, country: "Slovenia", time: .afternoon),
            stop("slo-2", .sight, "Lake Bled before breakfast", "The island church and the castle above it. At seven in the morning you get it nearly to yourself.", place: "Lake Bled", wiki: "Lake Bled", placeKind: .naturalFeature, country: "Slovenia", time: .earlyMorning, minutes: 150),
            stop("slo-3", .hike, "Vintgar Gorge boardwalk", "A wooden walkway pinned to the rock over a green river. Timed entry, book the first slot.", place: "Vintgar Gorge", wiki: "Vintgar Gorge", placeKind: .trail, country: "Slovenia", time: .morning, minutes: 150),
            stop("slo-4", .activity, "Vogel cable car", "Straight up from Bohinj to 1,500m, with the whole Triglav massif opposite and a short ridge walk at the top.", place: "Vogel", wiki: "Vogel", placeKind: .naturalFeature, country: "Slovenia", time: .morning, minutes: 240),
            stop("slo-5", .sight, "Drive the Vršič Pass to the Soča", "Fifty hairpins, each numbered, then the river on the far side. The water really is that colour.", place: "Vršič Pass", wiki: "Vršič Pass", placeKind: .naturalFeature, country: "Slovenia", time: .morning, minutes: 360),
            stop("slo-6", .neighborhood, "An evening in Ljubljana", "A car-free centre along the river, small enough to cover on foot in an evening.", place: "Ljubljana", wiki: "Ljubljana", placeKind: .neighborhood, country: "Slovenia", time: .evening, minutes: 240),
        ]
    )

    static let kazbegi = Entry(
        destination: Destination(
            id: "georgia-kazbegi",
            place: PlaceRef(
                name: "Kazbegi and Tbilisi",
                kind: .region,
                adminArea: "Mtskheta-Mtianeti",
                country: "Georgia",
                coordinate: Coordinate(42.66, 44.64),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Stepantsminda")
            ),
            headline: "5,000m peaks, sulphur baths, and dinners that go on too long",
            summary: """
            A sulphur-bath capital with a serious food and wine culture, three hours from the \
            Greater Caucasus. Kazbegi puts a fourteenth-century church on a ridge under a \
            glaciated 5,047m peak. Very cheap, and getting less obscure every year.
            """,
            ratings: [
                rating(.cost, 5, "Among the best value anywhere. Guesthouses USD 30 to 60 with breakfast, a full dinner with wine under USD 15."),
                rating(.food, 4.5, "Khinkali, khachapuri and a wine tradition eight thousand years old, fermented in buried clay. The supra is an event, not a meal."),
                rating(.hiking, 4.5, "Gergeti Glacier, Juta and the Truso valley are all serious day walks, and Svaneti is a multi-day trek further west."),
                rating(.nature, 4.5, "The Caucasus are higher than the Alps and far emptier, with shepherd tracks instead of via ferrata."),
                rating(.culture, 4, "Georgian script, polyphonic singing, and hilltop churches that have been in continuous use for eight centuries."),
                rating(.solitude, 3.5, "Gergeti church is busy with day trips from Tbilisi by midday. An hour further up the valley you see nobody."),
                rating(.weather, 3, "Tbilisi is 32°C and airless in July. The mountains are pleasant in summer and shut by snow from November."),
                rating(.accessibility, 2, "The mountain road is rough, marshrutka vans are cramped, and Tbilisi's old town is steep and uneven."),
            ],
            bestTimeToVisit: "June, or September into early October for the colour and the wine harvest",
            budget: BudgetBand(low: 40, high: 90),
            caveat: "The Georgian Military Highway to Kazbegi is landslide-prone and shared with freight lorries. It can take six hours instead of three."
        ),
        traits: DestinationTraits(
            climate: .temperate,
            terrain: [.mountains, .city, .countryside],
            region: .easternEurope,
            crowding: 2,
            idealDays: 6...10
        ),
        stops: [
            stop("geo-1", .lodging, "A few nights in old Tbilisi", "Wooden balconies, sulphur baths in the valley floor, and dinner that starts at nine.", place: "Tbilisi", wiki: "Tbilisi", placeKind: .lodging, country: "Georgia", time: .afternoon),
            stop("geo-2", .rest, "Sulphur baths at Abanotubani", "Private rooms by the hour under brick domes. Take the scrub, it is not optional as far as they are concerned.", place: "Abanotubani", wiki: "Abanotubani", placeKind: .venue, country: "Georgia", time: .evening, minutes: 90),
            stop("geo-3", .transit, "The Georgian Military Highway north", "Three hours in theory. Ananuri fortress and the Russia-Georgia Friendship Monument break it up.", place: "Ananuri", wiki: "Ananuri", placeKind: .transitHub, country: "Georgia", time: .morning, minutes: 300),
            stop("geo-4", .sight, "Gergeti Trinity Church", "On a ridge at 2,170m with Kazbek behind it. Walk up in ninety minutes rather than taking the 4x4.", place: "Gergeti Trinity Church", wiki: "Gergeti Trinity Church", placeKind: .landmark, country: "Georgia", time: .earlyMorning, minutes: 240),
            stop("geo-5", .hike, "Up towards Gergeti Glacier", "Continue past the church to the moraine. Six hours return, no shelter, weather turns fast.", place: "Mount Kazbek", wiki: "Mount Kazbek", placeKind: .trail, country: "Georgia", time: .morning, minutes: 420),
            stop("geo-6", .meal, "A supra in Sighnaghi", "Wine country on the way back east, with toasts that go on considerably longer than you expect.", place: "Sighnaghi", wiki: "Sighnaghi", placeKind: .restaurant, country: "Georgia", time: .evening, minutes: 240),
        ]
    )

    // MARK: - Asia

    static let kumanoKodo = Entry(
        destination: Destination(
            id: "kumano-kodo",
            place: PlaceRef(
                name: "Kumano Kodō",
                kind: .trail,
                adminArea: "Wakayama",
                country: "Japan",
                coordinate: Coordinate(33.84, 135.77),
                externalIDs: ExternalPlaceIDs(wikidataID: "Q1146115", wikipediaTitle: "Kumano Kodō")
            ),
            headline: "A thousand-year-old pilgrimage route through cedar and onsen towns",
            summary: """
            A network of waymarked pilgrimage trails across the Kii Peninsula, linking three \
            grand shrines. The Nakahechi route runs 70km over four to five days, sleeping in \
            family-run minshuku. Luggage forwarding between towns is standard.
            """,
            ratings: [
                rating(.hiking, 5, "Continuous waymarking, daily stages of 13 to 25km, steep forested climbs, and it ends at an onsen."),
                rating(.wellness, 4.5, "Yunomine has been in use for 1,800 years, and every guesthouse on the route has a bath waiting."),
                rating(.solitude, 4, "Far quieter than the Camino. A handful of walkers a day midweek outside the autumn colour weeks."),
                rating(.culture, 4.5, "Three grand shrines still in active use, and a route walked continuously since the Heian period."),
                rating(.food, 4, "Set kaiseki dinners at the guesthouses, mostly river fish and mountain vegetables. Almost nothing on the trail itself."),
                rating(.nature, 4, "Cedar plantation rather than wild forest for much of it, but the Nachi falls and the ridge sections are exceptional."),
                rating(.cost, 3, "Minshuku with two meals run JPY 12,000 to 18,000 per person. Modest for Japan, but paid up front."),
                rating(.weather, 3, "Very wet, one of Japan's rainiest regions. June's rainy season and the September typhoon window both close sections."),
                rating(.accessibility, 1.5, "Unpaved, root-crossed and frequently stepped. The shrines are reachable by bus; the route between them is not."),
            ],
            bestTimeToVisit: "Late October to November, or April, avoiding the June rainy season",
            budget: BudgetBand(low: 130, high: 220),
            caveat: "Minshuku on the Nakahechi book out three to six months ahead for autumn. This is not a spontaneous trip."
        ),
        traits: DestinationTraits(
            climate: .temperate,
            terrain: [.forest, .mountains, .countryside],
            region: .asia,
            crowding: 2,
            idealDays: 5...8
        ),
        stops: [
            stop("kum-1", .transit, "Train to Kii-Tanabe", "Two hours from Osaka. The trailhead bus leaves from outside the station.", place: "Tanabe, Wakayama", wiki: "Tanabe, Wakayama", placeKind: .transitHub, country: "Japan", time: .morning, minutes: 180),
            stop("kum-2", .hike, "Takijiri-ōji to Chikatsuyu", "The first day, and the steepest. Thirteen kilometres of cedar with a long climb out of the gate.", place: "Takijiri-ōji", wiki: "Kumano Kodō", placeKind: .trail, country: "Japan", time: .morning, minutes: 360),
            stop("kum-3", .lodging, "Minshuku in Chikatsuyu", "Futons, a shared bath, and a dinner of about nine small dishes at exactly six o'clock.", place: "Chikatsuyu", wiki: "Kumano Kodō", placeKind: .lodging, country: "Japan", time: .evening),
            stop("kum-4", .sight, "Kumano Hongū Taisha", "The route's central shrine, and the largest torii gate in the world down by the old riverbed site.", place: "Kumano Hongū Taisha", wiki: "Kumano Hongū Taisha", placeKind: .landmark, country: "Japan", time: .afternoon, minutes: 120),
            stop("kum-5", .rest, "Tsuboyu bath at Yunomine Onsen", "A wooden hut over a spring, booked in half-hour slots, one party at a time. A World Heritage site you sit in.", place: "Yunomine Onsen", wiki: "Yunomine Onsen", placeKind: .venue, country: "Japan", time: .evening, minutes: 60),
            stop("kum-6", .sight, "Nachi Falls and the pagoda", "Japan's tallest single-drop waterfall with a vermilion pagoda framing it. The last day of the walk.", place: "Nachi Falls", wiki: "Nachi Falls", placeKind: .naturalFeature, country: "Japan", time: .morning, minutes: 180),
        ]
    )

    static let sriLanka = Entry(
        destination: Destination(
            id: "sri-lanka",
            place: PlaceRef(
                name: "Sri Lanka",
                kind: .region,
                adminArea: "Southern & Uva",
                country: "Sri Lanka",
                coordinate: Coordinate(6.87, 81.05),
                externalIDs: ExternalPlaceIDs(wikipediaTitle: "Sri Lanka")
            ),
            headline: "Tea terraces, slow trains, and a south coast that is warm all year",
            summary: """
            Hill country tea estates linked by one of the great train rides, dropping to a \
            palm-backed southern coast and inland to Sigiriya and the old kingdoms. Small \
            enough to cross in a day, cheap enough to take your time.
            """,
            ratings: [
                rating(.cost, 5, "Guesthouses USD 25 to 60, a rice and curry spread for a couple of dollars, drivers for around USD 50 a day."),
                rating(.nature, 4.5, "Leopard and elephant in the national parks, whales off Mirissa, and tea country that goes on for hours."),
                rating(.beaches, 4, "The south coast from Weligama to Tangalle is warm, palm-backed and surfable. Rips are serious in places."),
                rating(.food, 4, "Rice and curry as ten small dishes, hoppers for breakfast, and the best short eats anywhere for the money."),
                rating(.culture, 4, "Sigiriya, the Dambulla caves and Kandy's temple, plus a tea industry that is its own colonial history lesson."),
                rating(.hiking, 3.5, "Ella Rock, Little Adam's Peak and the Horton Plains circuit. Hot, humid and mostly short."),
                rating(.weather, 3, "Two monsoons on opposite coasts, so somewhere is always dry, but the hill country is wet and cool year-round."),
                rating(.solitude, 3, "Ella and Mirissa are thoroughly on the circuit now. The east coast and the far south stay quiet."),
                rating(.accessibility, 2, "Uneven pavements, few ramps, and long road transfers on rough surfaces."),
            ],
            bestTimeToVisit: "December to March for the south and hill country, avoiding the May to September monsoon",
            budget: BudgetBand(low: 40, high: 95),
            caveat: "Road transfers take roughly twice as long as the map suggests. Ninety kilometres is a three hour drive, routinely."
        ),
        traits: DestinationTraits(
            climate: .tropical,
            terrain: [.beaches, .coast, .mountains, .forest],
            region: .asia,
            crowding: 3,
            idealDays: 10...16
        ),
        stops: [
            stop("sri-1", .sight, "Climb Sigiriya at opening", "A palace on top of a 200m rock, with the frescoes halfway up. Be at the gate at seven or bake.", place: "Sigiriya", wiki: "Sigiriya", placeKind: .landmark, country: "Sri Lanka", time: .earlyMorning, minutes: 210),
            stop("sri-2", .transit, "The train from Kandy to Ella", "Seven hours through tea terraces, second class reserved, windows down. One of the best train rides anywhere.", place: "Ella, Sri Lanka", wiki: "Ella, Sri Lanka", placeKind: .transitHub, country: "Sri Lanka", time: .morning, minutes: 420),
            stop("sri-3", .hike, "Little Adam's Peak at dawn", "Forty-five minutes up through tea for the valley opening below you. Ella Rock is the harder alternative.", place: "Ella, Sri Lanka", wiki: "Ella, Sri Lanka", placeKind: .trail, country: "Sri Lanka", time: .earlyMorning, minutes: 120),
            stop("sri-4", .activity, "Nine Arch Bridge between trains", "A colonial viaduct in the jungle. Check the timetable, the point is a train crossing it.", place: "Nine Arch Bridge", wiki: "Nine Arch Bridge", placeKind: .landmark, country: "Sri Lanka", time: .morning, minutes: 90),
            stop("sri-5", .beach, "Down to Mirissa and the south coast", "Warm water, surf schools, and whale boats leaving at 6am from November to April.", place: "Mirissa", wiki: "Mirissa", placeKind: .beach, country: "Sri Lanka", time: .afternoon, minutes: 300),
            stop("sri-6", .neighborhood, "Galle Fort in the evening", "Dutch ramparts you can walk the full circuit of, best in the hour before sunset.", place: "Galle", wiki: "Galle", placeKind: .neighborhood, country: "Sri Lanka", time: .evening, minutes: 180),
        ]
    )
}
