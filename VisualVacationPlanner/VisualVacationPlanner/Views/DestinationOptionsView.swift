import SwiftUI

/// Screen 2, the destination options, as a vertical scroll of photo-led cards.
struct DestinationOptionsView: View {
    let request: TripRequest

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router
    @State private var viewModel: DestinationOptionsViewModel?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Metrics.cardSpacing) {
                switch viewModel?.state ?? .idle {
                case .idle, .loading:
                    loadingState
                case .loaded(let options):
                    loadedState(options)
                case .failed(let message):
                    failureState(message)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.bottom, 48)
        }
        .background(Theme.Palette.ink)
        .scrollIndicators(.hidden)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { toolbarContent }
        .task {
            if viewModel == nil {
                viewModel = DestinationOptionsViewModel(request: request, environment: environment)
            }
            await viewModel?.load()
        }
    }

    // MARK: - States

    @ViewBuilder
    private var loadingState: some View {
        promptRecap()

        // Skeletons in the shape of the real cards, so the page doesn't jump
        // when content lands.
        ForEach(0..<3, id: \.self) { index in
            VStack(alignment: .leading, spacing: 14) {
                RoundedRectangle(cornerRadius: Theme.Metrics.photoCorner, style: .continuous)
                    .fill(Theme.Palette.elevated)
                    .aspectRatio(4.0 / 5.0, contentMode: .fit)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Theme.Palette.elevated)
                    .frame(width: 140, height: 20)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Theme.Palette.elevated)
                    .frame(maxWidth: .infinity)
                    .frame(height: 12)
            }
            .opacity(0.55)
            .shimmer(delay: Double(index) * 0.15)
        }
        .accessibilityLabel("Finding destinations")
    }

    @ViewBuilder
    private func loadedState(_ options: DestinationOptions) -> some View {
        promptRecap()

        ForEach(options.destinations) { destination in
            DestinationCardView(
                destination: destination,
                photos: viewModel?.photos(for: destination) ?? [],
                onOpen: { router.push(.destinationDetail(destination, request)) }
            )
        }
    }

    @ViewBuilder
    private func failureState(_ message: String) -> some View {
        ContentUnavailableView {
            Label("No suggestions", systemImage: "map")
        } description: {
            Text(message)
        } actions: {
            Button("Try again") {
                Task { await viewModel?.reload() }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.Palette.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    // MARK: - Header

    @ViewBuilder
    private func promptRecap() -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("You asked for")
                .kickerStyle()

            Text(request.initialPrompt)
                .font(.system(size: 17, design: .serif))
                .foregroundStyle(Theme.Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(Theme.Palette.hairline)
                .frame(height: 1)
                .padding(.top, 6)
        }
        .padding(.top, 8)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                router.pop()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
            }
            .tint(Theme.Palette.primaryText)
            .accessibilityLabel("Back to the prompt")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button("Start over") {
                router.startOver()
            }
            .font(.system(size: 13))
            .tint(Theme.Palette.secondaryText)
        }
    }
}

/// A slow travelling highlight for skeleton content.
private struct ShimmerModifier: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.06), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .offset(x: phase * 400)
                    .allowsHitTesting(false)
                }
            }
            .task {
                guard !reduceMotion else { return }
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                    phase = 1.6
                }
            }
    }
}

private extension View {
    func shimmer(delay: Double = 0) -> some View {
        modifier(ShimmerModifier(delay: delay))
    }
}

#Preview("Loaded") {
    NavigationStack {
        DestinationOptionsView(
            request: TripRequest(prompt: "Ten days somewhere with serious cliffs, great hiking and hardly anyone around")
        )
    }
    .environment(AppEnvironment.preview())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}

#Preview("Loading") {
    NavigationStack {
        DestinationOptionsView(
            request: TripRequest(prompt: "Somewhere warm and walkable with great food")
        )
    }
    .environment(
        AppEnvironment(
            planner: CatalogTripPlanningService(latency: .seconds(120)),
            placeImages: ImageProviderRegistry(providers: [SamplePlaceImageProvider()]),
            ambienceImages: ImageProviderRegistry(providers: [SampleAmbienceImageProvider()])
        )
    )
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
