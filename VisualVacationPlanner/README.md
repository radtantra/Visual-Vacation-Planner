# Visual Vacation Planner

AI trip planning where the photographs are the argument. You describe a trip; you
get destinations, ratings and eventually a day by day itinerary, each backed by
real, correctly attributed photographs of the actual place, so you decide on what
somewhere looks like rather than on how it was described.

**Status: all five pages built.** Everything runs against live Wikimedia imagery,
and destinations are ranked from the prompt rather than fixed. The one thing still
outstanding is step 2 proper: the ranking is a local scoring engine, not the Claude
API. See "Where the prompt is interpreted" below.

## Requirements

- **Xcode 16 or newer** (the project file uses synchronized folder groups)
- iOS 17+ deployment target, SwiftUI, MVVM
- A network connection, for photographs

Open `VisualVacationPlanner.xcodeproj` and run. Files are picked up from the
folder structure automatically, so adding a Swift file never means editing the
project file.

## Layout

```
VisualVacationPlanner/
├── App/            Composition root, router, root view
├── Models/         Destination, RatingCategory, ItineraryItem, ImageResult, PlaceRef
├── Services/
│   ├── ImageProviders/   The provider abstraction, Wikimedia, sample fallbacks
│   └── TripPlanning/     Planner protocol, prompt interpreter, catalog ranking
├── ViewModels/     One per screen, @Observable
├── Views/          Screens, with reusable pieces in Components/
├── DesignSystem/   Theme, placeholder gradients
└── SampleData/     The destination catalog and verified ambience articles
```

## The image layer

**Photos are never supplied by the planner.** The planner names real places; the
image layer decides what they look like. Letting a language model hand back photo
URLs is how you end up with a picture of the wrong beach.

**Two separate registries, not one with a flag.** `AppEnvironment` holds
`placeImages` and `ambienceImages`. The wallpaper behind the prompt field and a
photo of a specific hotel are different kinds of claim, so they are different
objects.

**Every image carries a fidelity.** `.exact`, `.nearby`, `.representative`,
`.decorative`. It is `Comparable`, queries carry a minimum, and the registry
enforces the floor. Anything below `.exact` gets a visible chip, so the app says
"Nearby" rather than implying it is the spot.

**Licence is modelled, not assumed.** `PhotoLicense` distinguishes public domain,
specific CC licences and provider terms. `requiresVisibleCredit` drives the
attribution overlay, and anything we cannot account for is dropped rather than
shown and apologised for later.

**Placeholder providers never pad real results.** `isFallbackOnly` on
`ImageProviderCapabilities` means the gradient providers are only consulted when
everything else came back empty. Without it, a short Wikimedia result got topped
up with colour fields credited to invented photographers.

### WikimediaImageProvider

Two calls per place: `page/media-list` for the files on an article (with real
human-written captions and a `leadImage` flag), then a batched `imageinfo` call
for author, licence and true pixel dimensions.

Most of the work is filtering, because Wikipedia geography articles are not photo
galleries. Rejected: maps, flags, climate charts and locator dots; satellite and
orbital imagery, including by author, since ESA and NASA credit themselves;
anything with a pre-2000 year in the filename or capture date, which is what
stops the Faroe Islands leading with British troops in 1940; and for place
galleries, anything not explicitly Creative Commons, which is a blunt but very
effective way to keep public-domain paintings and engravings out.

If an exact article title misses, it falls back to Wikipedia search. That is what
will keep this working in step 2, when destination names come from the planner
rather than from a fixture.

Ambience takes a different path: one `pageimages` call returns the lead
photograph for every article at once. The article list in `SampleData` was
checked by hand, because a surprising number of place articles use a montage or
an SVG as their lead image.

| Provider | Best fidelity | Status |
|---|---|---|
| Wikimedia Commons | `.exact` / `.nearby` | Live |
| Wikivoyage | n/a, destination text | Live, for discovery rather than photos |
| Google Places | `.exact` | Planned. Strong on hotels and restaurants. |
| Flickr | `.nearby` | Planned. Must filter to CC per photo. |
| Sample gradients | `.exact` / `.decorative` | Offline fallback only |

In production these belong behind our own backend, to cache them and to keep a
sane User-Agent on the Wikimedia APIs. The protocol does not change when that
moves.

## Where the prompt is interpreted

`PromptInterpreter` turns free text into a `TripCriteria`: categories in the order
they were mentioned, plus climate, terrain, region, a daily budget, a trip length,
whether crowds were something to avoid, and any place names it can spot.
`CatalogTripPlanningService` ranks candidates against that and returns up to ten.

The cut is relative to the best match rather than a fixed count, in
`relevant(in:max:)`. If three places fit the prompt well and the fourth is a
stretch, three is the right answer; padding out to ten makes the page worse.

Candidates come from two places:

- **`DestinationCatalog`**, twelve hand-written destinations with authored ratings,
  reasons, caveats, budgets and real itinerary stops. Good depth, no breadth.
- **`WikivoyageDestinationService`**, which covers the rest of the world. It
  resolves the place someone named, then reads that article's own "Cities" and
  "Other destinations" sections, which are editor-curated shortlists of where to
  actually go. Summaries are the article's text; nothing is written by us.

When a prompt names a place, discovery leads and catalog entries survive only if
they are genuinely in that place. Getting this wrong is the most obvious possible
failure, so containment is checked three ways, in `WikivoyageDestinationService.belongs`:

1. Reject outright if the candidate's own text names a *different* country. This
   is the test that does the real work, and it runs before anything else can wave
   a candidate through.
2. Accept if the text names the scope.
3. Otherwise fall back to distance, with a radius that depends on whether the
   scope is a country or a city. Borobudur's article says "Central Java" and never
   says "Indonesia", so distance is what keeps it.

Verified against Indonesia, Japan and Peru: every returned destination was in the
right country.

Discovered destinations are rated by `ExtractRatingDeriver`, which scores only the
categories the guide actually discusses and uses a **sentence from the guide** as
the reason under each one. Nothing is invented: if the article does not talk about
nightlife, nightlife does not appear. Two sentences are never reused across
categories, since the same line showing up twice reads as a bug.

The detail screen re-derives from the full article rather than the intro, because
MediaWiki only returns full text one page at a time and that screen is looking at
exactly one destination. An intro paragraph yields one rating whose reason is the
paragraph itself.

These are weaker than the authored ratings in `DestinationCatalog`, which carry
specific numbers and named trade-offs. That gap is what the Claude API closes.

Traits are inferred only from things that can be observed, latitude for climate and
the article's own words for terrain, and are used for ranking rather than shown.

The interpretation is keyword matching, and it is not pretending to be anything
else. What it buys is that page 2 genuinely responds to the prompt, and that page 3
rates each place on what was actually asked about rather than a fixed list.

Replacing it with the Claude API is a change to two types. The seam is
`TripPlanningService` in, `TripCriteria` and the `Codable` models out. Nothing in
the views or view models knows which one produced the answer. That step needs an
API key and the backend to hold it, neither of which exists yet.

Categories with no authored rating are dropped rather than invented, and the
ranking mildly penalises destinations it cannot speak to on a requested axis. A
missing score is more honest than a fabricated one.

## Interaction notes

- Tapping any photograph shows its real caption in place. The photo never moves
  and is never replaced, so you are always reading about something you can still
  see. Shared by the carousel and the detail grid via `CaptionablePhoto`.
- Destination cards show the estimated daily budget and nothing else underneath.
  Best-time-to-visit was competing with it for the same glance and losing.
- Page 3 opens on a full-bleed horizontal carousel of everything we have, with a
  counter and per-photo credit. There is no separate photo section further down:
  the pictures are the argument, so they lead rather than being a reward for
  scrolling past the text.
- Star ratings do not appear on the destination cards. They live on the detail
  screen, where there is room for the sentence behind each score, which is the
  part that earns any trust, and where they reflect the prompt's own criteria.
- Every itinerary stop is a real named place carrying a Wikipedia title, which is
  what lets page 5 find photographs of that exact spot rather than of the region.
- Dark mode only, on purpose. Photographs read as the subject on a dark ground.

## Where the remaining steps plug in

| Step | What changes |
|---|---|
| 2, Real AI | Replace `CatalogTripPlanningService` and `PromptInterpreter` with a backend client. Needs an API key and somewhere to keep it. |
| 5, Conversational | `TripRequest` is already a turn list; `appending(revision:)` exists, revisions already feed the interpreter, and `AppRouter.startOver()` is wired to the toolbar. No UI for it yet. |

## Known gaps

- The planner is a scoring engine, not a language model.
- Discovered destinations have no budget and no caveat, because those are authored
  fields. Their ratings are derived from guide text and are noticeably blunter than
  the authored ones. This is the clearest thing an LLM would fix.
- Ranking *within* a correctly scoped country is still weak. A prompt for Peruvian
  mountains can lead with an Amazon city, because a discovered destination's
  terrain is guessed from one paragraph.
- Discovery costs four or five API calls per prompt. It belongs behind our backend
  with a cache before this goes anywhere near real traffic.
- No UI for "swap this out" or "change the itinerary" yet, though the data model
  supports revisions.
- No tests. The first ones worth writing are around `ImageProviderRegistry`
  fidelity and licence filtering, and `WikimediaImageProvider`'s subject filters.
- `SWIFT_VERSION` is 5.0 with minimal strict concurrency. Bumping to Swift 6 is a
  later, separate change.
