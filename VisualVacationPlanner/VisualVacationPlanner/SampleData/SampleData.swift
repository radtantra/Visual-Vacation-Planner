import Foundation

/// Fixtures that are not destinations.
///
/// The destination catalog and the prompt interpretation that ranks it now live
/// in `DestinationCatalog` and `PromptInterpreter`. What is left here is the
/// content the prompt screen needs.
enum SampleData {

    /// Each of these was checked to make sure its lead image is an actual
    /// photograph rather than a montage, a map or an SVG, which a surprising
    /// number of place articles use.
    static let ambientArticles = [
        "Lofoten",
        "Cinque Terre",
        "Plitvice Lakes National Park",
        "Zhangjiajie National Forest Park",
        "Bled",
        "Hạ Long Bay",
        "Machu Picchu",
        "Banff National Park",
        "Bagan",
    ]

    static let examplePrompts = [
        "Ten days somewhere with serious cliffs and hardly anyone around",
        "Warm, walkable, great food, under $120 a day",
        "A week of hiking where I don't have to organise anything",
        "Somewhere in shoulder season that isn't overrun yet",
    ]
}
