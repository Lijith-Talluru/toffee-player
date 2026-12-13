import SwiftUI

/// Reusable SwiftUI host for the animated Toffee mascot.
/// Currently renders the native layered SwiftUI animator (`ToffeeAnimatedMascotView`)
/// driven by `ToffeeMascotStateMapper`, ready to swap in `Rive` when `toffee_mascot.riv` is added.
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

    var body: some View {
        ToffeeAnimatedMascotView(inputs: inputs, size: size)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Toffee mascot")
            .accessibilityValue(inputs.isPlaying ? "Listening to music" : (inputs.isSleeping ? "Sleeping" : "Idle"))
    }
}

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
