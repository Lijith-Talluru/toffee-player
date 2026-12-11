import SwiftUI
#if canImport(RiveRuntime)
import RiveRuntime
#endif

/// Reusable SwiftUI wrapper for the animated Toffee Rive character (`toffee_mascot.riv`).
/// Automatically synchronizes playback state to `ToffeeStateMachine` inputs when the
/// exported `.riv` file is present in the app bundle, and falls back cleanly to the
/// static `ToffeeMascotView` artwork before `.riv` export is added.
struct ToffeeRiveMascotView: View {
    let snapshot: PlaybackStateSnapshot
    var preferredMode: ToffeeMascotMode = .automatic
    var context: ToffeeMascotStateMapper.ScreenContext = .standard
    var size: CGFloat = 120
    var fallbackStyle: ToffeeMascotView.Style? = nil

    private var inputs: ToffeeRiveInputs {
        ToffeeMascotStateMapper.map(
            snapshot: snapshot,
            preferredMode: preferredMode,
            context: context
        )
    }

    private var hasBundledRiveAsset: Bool {
        Bundle.main.url(forResource: "toffee_mascot", withExtension: "riv") != nil
    }

    var body: some View {
        Group {
            #if canImport(RiveRuntime)
            if hasBundledRiveAsset {
                RiveMascotHostView(inputs: inputs)
                    .frame(width: size, height: size)
            } else {
                fallbackView
            }
            #else
            fallbackView
            #endif
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Toffee mascot")
        .accessibilityValue(inputs.isPlaying ? "Listening to music" : (inputs.isSleeping ? "Sleeping" : "Idle"))
    }

    @ViewBuilder
    private var fallbackView: some View {
        if let fallbackStyle {
            ToffeeMascotView(style: fallbackStyle)
        } else {
            ToffeeMascotView(style: .badge(size: size))
        }
    }
}

#if canImport(RiveRuntime)
@MainActor
private struct RiveMascotHostView: View {
    let inputs: ToffeeRiveInputs

    @StateObject private var riveViewModel = RiveViewModel(
        fileName: "toffee_mascot",
        stateMachineName: "ToffeeStateMachine",
        artboardName: "Toffee"
    )

    var body: some View {
        riveViewModel.view()
            .onAppear {
                applyInputs(inputs)
            }
            .onChange(of: inputs) { _, updated in
                applyInputs(updated)
            }
    }

    private func applyInputs(_ value: ToffeeRiveInputs) {
        riveViewModel.setInput("isPlaying", value: value.isPlaying)
        riveViewModel.setInput("isPaused", value: value.isPaused)
        riveViewModel.setInput("isSinging", value: value.isSinging)
        riveViewModel.setInput("isDancing", value: value.isDancing)
        riveViewModel.setInput("isSleeping", value: value.isSleeping)
        riveViewModel.setInput("mood", value: value.mood)
        riveViewModel.setInput("energy", value: value.energy)
    }
}
#endif

#if DEBUG
#Preview {
    VStack(spacing: 24) {
        ToffeeRiveMascotView(
            snapshot: PreviewFixtures.activePlayback,
            preferredMode: .listening,
            size: 132
        )
        ToffeeRiveMascotView(
            snapshot: .empty,
            context: .emptyState,
            size: 100
        )
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
#endif
