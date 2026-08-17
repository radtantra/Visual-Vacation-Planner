import SwiftUI

/// Page 5. Everything we can find of one specific stop.
///
/// This is the screen the whole app was described around: tap the hotel, the
/// beach, the walk, the arrival, and see what that moment of the trip actually
/// looks like. Tapping any photo gives its caption in place, same as everywhere
/// else.
struct PlacePhotosView: View {
    let item: ItineraryItem

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router
    @State private var viewModel: PlacePhotosViewModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                if let photos = viewModel?.photos, !photos.isEmpty {
                    PhotoMosaic(images: photos)
                        .padding(.horizontal, Theme.Metrics.screenPadding)
                } else if viewModel?.didFinish == true {
                    emptyState
                } else {
                    loadingState
                }
            }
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
                viewModel = PlacePhotosViewModel(item: item, environment: environment)
            }
            await viewModel?.load()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: item.kind.systemImageName)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.Palette.accent)
                Text(item.place?.subtitle ?? "")
                    .kickerStyle()
            }

            Text(item.place?.name ?? item.title)
                .font(Theme.Typography.display(32, weight: .medium))
                .foregroundStyle(Theme.Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.detail)
                .font(.system(size: 14))
                .foregroundStyle(Theme.Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)

            if let count = viewModel?.photos.count, count > 0 {
                Text("\(count) photographs")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.tertiaryText)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 24)
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(Theme.Palette.tertiaryText)
            Text("Looking for photographs of this exact spot")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No photographs", systemImage: "photo.badge.exclamationmark")
        } description: {
            // Said plainly rather than hidden. The alternative is showing
            // pictures of somewhere else, which is the thing this app exists
            // not to do.
            Text("We couldn't find photographs we can verify are of this exact place, so we'd rather show you none.")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
        .padding(.horizontal, Theme.Metrics.screenPadding)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                router.pop()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Itinerary")
                        .font(.system(size: 15))
                }
            }
            .tint(Theme.Palette.primaryText)
            .accessibilityLabel("Back to the itinerary")
        }
    }
}

#Preview {
    NavigationStack {
        PlacePhotosView(item: DestinationCatalog.lofoten.stops[2])
    }
    .environment(AppEnvironment.preview())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
