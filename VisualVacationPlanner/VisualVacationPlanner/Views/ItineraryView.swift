import SwiftUI

/// Page 4. The day by day plan, told in photographs.
///
/// Every stop leads with a picture of the actual place rather than an icon and a
/// line of text, because the point of the app is to let someone picture the trip
/// before committing to it. The text is caption material underneath.
struct ItineraryView: View {
    let destination: Destination
    let request: TripRequest

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router
    @State private var viewModel: ItineraryViewModel?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header

                switch viewModel?.state ?? .idle {
                case .idle, .loading:
                    buildingState
                case .loaded(let itinerary):
                    days(of: itinerary)
                    notes(itinerary.notes)
                case .failed(let message):
                    failureState(message)
                }
            }
            .padding(.bottom, 56)
        }
        .background(Theme.Palette.ink)
        .scrollIndicators(.hidden)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { toolbarContent }
        .task {
            if viewModel == nil {
                viewModel = ItineraryViewModel(
                    destination: destination,
                    request: request,
                    environment: environment
                )
            }
            await viewModel?.load()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(destination.place.subtitle)
                .kickerStyle()

            Text(destination.name)
                .font(Theme.Typography.display(34, weight: .medium))
                .foregroundStyle(Theme.Palette.primaryText)

            if let itinerary = viewModel?.itinerary {
                Text("\(itinerary.days.count) days, \(itinerary.allItems.count) stops")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 26)
    }

    // MARK: - Days

    @ViewBuilder
    private func days(of itinerary: Itinerary) -> some View {
        ForEach(itinerary.days) { day in
            VStack(alignment: .leading, spacing: 16) {
                dayHeading(day)

                ForEach(day.items) { item in
                    ItineraryStopCard(
                        item: item,
                        photo: viewModel?.photo(for: item),
                        onTap: { router.push(.placePhotos(item)) }
                    )
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.bottom, 38)
        }
    }

    private func dayHeading(_ day: ItineraryDay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Day \(day.dayNumber)")
                    .kickerStyle(color: Theme.Palette.accent)
                Rectangle()
                    .fill(Theme.Palette.hairline)
                    .frame(height: 1)
            }

            Text(day.title)
                .font(Theme.Typography.display(23, weight: .medium))
                .foregroundStyle(Theme.Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - States

    private var buildingState: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: Theme.Metrics.photoCorner, style: .continuous)
                    .fill(Theme.Palette.elevated)
                    .frame(height: 210)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Theme.Palette.elevated)
                    .frame(width: 180, height: 18)
            }
        }
        .opacity(0.5)
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .accessibilityLabel("Building your itinerary")
    }

    @ViewBuilder
    private func failureState(_ message: String) -> some View {
        ContentUnavailableView {
            Label("No itinerary", systemImage: "calendar.badge.exclamationmark")
        } description: {
            Text(message)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    @ViewBuilder
    private func notes(_ notes: [String]) -> some View {
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Before you book")
                    .kickerStyle()

                ForEach(notes, id: \.self) { note in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(Theme.Palette.accent.opacity(0.8))
                            .frame(width: 4, height: 4)
                            .padding(.top, 7)
                        Text(note)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.Palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Theme.Palette.elevated,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .padding(.horizontal, Theme.Metrics.screenPadding)
        }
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
            .accessibilityLabel("Back to \(destination.name)")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button("Start over") { router.startOver() }
                .font(.system(size: 13))
                .tint(Theme.Palette.secondaryText)
        }
    }
}

/// One stop, led by a photograph of the place it happens at.
private struct ItineraryStopCard: View {
    let item: ItineraryItem
    let photo: ImageResult?
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                photoBlock
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.photoCorner, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Metrics.photoCorner, style: .continuous)
                            .strokeBorder(Theme.Palette.hairline, lineWidth: 0.5)
                    }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: item.kind.systemImageName)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.Palette.accent)

                    if let time = item.timeOfDay {
                        Text(time.label)
                            .kickerStyle(color: Theme.Palette.tertiaryText)
                    }

                    if let minutes = item.durationMinutes {
                        Text(Self.duration(minutes))
                            .kickerStyle(color: Theme.Palette.tertiaryText)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 12)

                Text(item.title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.Palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)

                Text(item.detail)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(item.supportsPhotoDeepDive ? "Opens photos of this stop" : "")
    }

    @ViewBuilder
    private var photoBlock: some View {
        ZStack(alignment: .bottomTrailing) {
            if let photo {
                PhotoView(image: photo)
                    .overlay { PhotoAttributionOverlay(image: photo, isCompact: true) }
            } else {
                PlaceholderGradient(seed: ImageResult.stableSeed(from: item.id))
                    .overlay { ProgressView().tint(Theme.Palette.tertiaryText) }
            }

            if item.supportsPhotoDeepDive {
                Label("See this place", systemImage: "photo.on.rectangle.angled")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.45), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
                    .padding(10)
            }
        }
    }

    private static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let hours = Double(minutes) / 60
        return hours == hours.rounded()
            ? "\(Int(hours)) hr"
            : String(format: "%.1f hr", hours)
    }
}

#Preview {
    NavigationStack {
        ItineraryView(
            destination: DestinationCatalog.lofoten.destination,
            request: TripRequest(prompt: "A week of hiking with hardly anyone around")
        )
    }
    .environment(AppEnvironment.preview())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
