import SwiftUI

/// Screen 1, the free-text prompt, over a drifting photo wall.
///
/// Composed so the photography is the ground and the interface floats on it:
/// no card, no boxes, one field and one button. The example prompts do real
/// work, they show the level of specificity the planner responds well to,
/// without a tooltip explaining it.
struct PromptEntryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppRouter.self) private var router

    @State private var viewModel: PromptEntryViewModel?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ZStack {
            AmbientBackdropView(images: viewModel?.ambientImages ?? [])

            if let viewModel {
                content(viewModel: viewModel)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            // Built here rather than in `init` so it gets the environment that
            // was actually injected, previews included.
            if viewModel == nil {
                viewModel = PromptEntryViewModel(environment: environment)
            }
            await viewModel?.loadAmbientImages()
        }
        .onTapGesture {
            isFieldFocused = false
        }
    }

    @ViewBuilder
    private func content(viewModel: PromptEntryViewModel) -> some View {
        @Bindable var viewModel = viewModel

        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)

            Text("Visual Vacation Planner")
                .kickerStyle(color: Theme.Palette.primaryText.opacity(0.85))
                .padding(.bottom, 16)

            Text("Where are\nyou going?")
                .font(Theme.Typography.screenTitle)
                .foregroundStyle(Theme.Palette.primaryText)
                .lineSpacing(2)
                .shadow(color: .black.opacity(0.5), radius: 16, y: 4)

            Text("Describe the trip you want. Every place we suggest comes with real photographs of it.")
                .font(Theme.Typography.body)
                .foregroundStyle(Theme.Palette.primaryText.opacity(0.82))
                .shadow(color: .black.opacity(0.5), radius: 8, y: 2)
                .padding(.top, 12)
                .padding(.trailing, 24)

            promptField(viewModel: $viewModel)
                .padding(.top, 26)

            if !isFieldFocused && viewModel.promptText.isEmpty {
                examples(viewModel: viewModel)
                    .padding(.top, 18)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            submitButton(viewModel: viewModel)
                .padding(.top, 20)
        }
        // Anchored low, like a magazine cover, the photography gets the top
        // two-thirds of the screen.
        .padding(.bottom, 24)
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .animation(.snappy(duration: 0.28), value: isFieldFocused)
        .animation(.snappy(duration: 0.28), value: viewModel.promptText.isEmpty)
    }

    private func promptField(viewModel: Bindable<PromptEntryViewModel>) -> some View {
        TextField(
            "",
            text: viewModel.promptText,
            prompt: Text("Ten days somewhere with serious cliffs and hardly anyone around…")
                .foregroundStyle(Theme.Palette.tertiaryText),
            axis: .vertical
        )
        .textFieldStyle(.plain)
        .font(Theme.Typography.headline)
        .foregroundStyle(Theme.Palette.primaryText)
        .tint(Theme.Palette.accent)
        .lineLimit(2...6)
        .focused($isFieldFocused)
        .submitLabel(.go)
        .onSubmit(submit)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    isFieldFocused ? Theme.Palette.accent.opacity(0.55) : Theme.Palette.hairline,
                    lineWidth: 1
                )
        }
        .animation(.easeOut(duration: 0.2), value: isFieldFocused)
    }

    private func examples(viewModel: PromptEntryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Try")
                .kickerStyle()

            ForEach(viewModel.examplePrompts, id: \.self) { example in
                Button {
                    viewModel.useExample(example)
                    isFieldFocused = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.left")
                            .font(.system(size: 10, weight: .semibold))
                        Text(example)
                            .font(.system(size: 13))
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Theme.Palette.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func submitButton(viewModel: PromptEntryViewModel) -> some View {
        Button(action: submit) {
            HStack(spacing: 8) {
                Text("Show me")
                Image(systemName: "arrow.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Theme.Palette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                Theme.Palette.primaryText.opacity(viewModel.canSubmit ? 1 : 0.35),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.canSubmit)
        .animation(.easeOut(duration: 0.2), value: viewModel.canSubmit)
    }

    private func submit() {
        guard let request = viewModel?.makeRequest() else { return }
        isFieldFocused = false
        router.push(.destinationOptions(request))
    }
}

#Preview {
    NavigationStack {
        PromptEntryView()
    }
    .environment(AppEnvironment.preview())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
