import SwiftUI

/// Screen 3. What one destination is actually like.
///
/// Built photograph first: a full bleed hero with the name set over it, then the
/// written detail, then a photo wall. The star ratings live here rather than on
/// the card because this is the only place with room to show the sentence behind
/// each score, which is the part that earns any trust.
struct DestinationDetailView: View {
    let destination: Destination
    let request: TripRequest

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router
    @State private var viewModel: DestinationDetailViewModel?
    @State private var visibleHeroID: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero

                VStack(alignment: .leading, spacing: 24) {
                    Text(destination.summary)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.Palette.secondaryText)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    if let caveat = destination.caveat {
                        caveatCallout(caveat)
                    }

                    if !currentRatings.isEmpty {
                        ratingsSection
                    } else if viewModel?.isLoading == false {
                        unratedNote
                    }

                    generateButton
                }
                .padding(.horizontal, Theme.Metrics.screenPadding)
                .padding(.top, 24)
                .padding(.bottom, 48)
                .animation(.snappy(duration: 0.3), value: viewModel?.photos.isEmpty ?? true)
            }
        }
        .background(Theme.Palette.ink)
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            if viewModel == nil {
                viewModel = DestinationDetailViewModel(
                    destination: destination,
                    request: request,
                    environment: environment
                )
            }
            await viewModel?.load()
        }
    }

    // MARK: - Hero

    /// A full-bleed carousel of every photograph we have, with the title set
    /// over it.
    ///
    /// This replaced a single static cover image, and it absorbed the photo grid
    /// that used to sit at the bottom of the page. Both changes point the same
    /// way: the pictures are the argument, so they should be the first thing you
    /// touch rather than a reward for scrolling past the text.
    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            heroPhotos
                .frame(height: 470)
                .frame(maxWidth: .infinity)

            // Keeps the title readable over any photograph and ties the images
            // into the dark page below. Non-interactive so it never eats a swipe.
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.45), location: 0),
                    .init(color: .clear, location: 0.30),
                    .init(color: .black.opacity(0.30), location: 0.58),
                    .init(color: .black.opacity(0.85), location: 0.86),
                    .init(color: Theme.Palette.ink, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 6) {
                Text(destination.place.subtitle)
                    .kickerStyle(color: .white.opacity(0.75))

                Text(destination.name)
                    .font(Theme.Typography.display(38, weight: .medium))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 14, y: 3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(destination.headline)
                    .font(.system(size: 15, design: .serif))
                    .italic()
                    .foregroundStyle(.white.opacity(0.88))
                    .shadow(color: .black.opacity(0.5), radius: 8, y: 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.bottom, 20)
            .allowsHitTesting(false)
        }
        .frame(height: 470)
    }

    @ViewBuilder
    private var heroPhotos: some View {
        let photos = viewModel?.photos ?? []

        if photos.isEmpty {
            PlaceholderGradient(seed: ImageResult.stableSeed(from: destination.id))
                .overlay(alignment: .top) {
                    ProgressView()
                        .tint(.white.opacity(0.7))
                        .padding(.top, 140)
                }
        } else {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(photos) { image in
                        PhotoView(image: image)
                            .containerRelativeFrame(.horizontal)
                            .id(image.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $visibleHeroID, anchor: .center)
            .overlay(alignment: .topTrailing) {
                heroBadges(photos: photos)
            }
        }
    }

    /// Photo counter and credit, stacked clear of both the status bar and the
    /// back button, which the previous top-right placement collided with.
    @ViewBuilder
    private func heroBadges(photos: [ImageResult]) -> some View {
        let index = photos.firstIndex { $0.id == visibleHeroID } ?? 0
        let current = photos[min(index, photos.count - 1)]

        VStack(alignment: .trailing, spacing: 6) {
            Text("\(index + 1) / \(photos.count)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.black.opacity(0.42), in: Capsule())

            Text(current.attribution.creditLine)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.black.opacity(0.42), in: Capsule())
        }
        .padding(.top, 112)
        .padding(.trailing, 14)
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.2), value: visibleHeroID)
    }

    // MARK: - Sections

    private func caveatCallout(_ caveat: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.Palette.accent)
                .padding(.top, 1)

            Text(caveat)
                .font(.system(size: 13))
                .foregroundStyle(Theme.Palette.primaryText.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.Palette.accent.opacity(0.10),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.Palette.accent.opacity(0.25), lineWidth: 0.5)
        }
    }

    /// Authored ratings when the destination has them, otherwise the ones
    /// derived from its guide article.
    private var currentRatings: [CategoryRating] {
        viewModel?.ratings ?? destination.ratings
    }

    private var ratingsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionLabel("How it scores on what you asked for")

            ForEach(currentRatings) { rating in
                VStack(alignment: .leading, spacing: 6) {
                    RatingChip(rating: rating)
                    Text(rating.reason)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// Shown when a destination came from global discovery rather than the
    /// authored catalog. Saying we have not scored it is better than inventing
    /// five numbers to fill the space.
    private var unratedNote: some View {
        Text("We haven't scored this destination against your criteria yet, so the photographs and the summary are all we're standing behind here.")
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Palette.tertiaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func sectionLabel(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text)
                .kickerStyle()
            Rectangle()
                .fill(Theme.Palette.hairline)
                .frame(height: 1)
        }
    }

    /// Only appears once the photos are in, so the primary action never sits
    /// under a half-loaded page.
    @ViewBuilder
    private var generateButton: some View {
        if viewModel?.photos.isEmpty == false {
            Button {
                router.push(.itinerary(destination, request))
            } label: {
                HStack(spacing: 8) {
                    Text("Generate Itinerary")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .semibold))
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.Palette.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Theme.Palette.primaryText, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .accessibilityHint("Builds a day by day plan for \(destination.name)")
        }
    }
}

#Preview {
    NavigationStack {
        DestinationDetailView(
            destination: DestinationCatalog.faroeIslands.destination,
            request: TripRequest(prompt: "Cliffs and hardly anyone around")
        )
    }
    .environment(AppEnvironment.preview())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
