import SwiftUI

/// High-level visual state derived from `ToffeeRiveInputs` for the native SwiftUI mascot animator.
enum ToffeePuppetState: String, Equatable, Sendable {
    case idle
    case listening
    case singing
    case dancing
    case sleeping
    case happy
    case paused

    static func resolve(from inputs: ToffeeRiveInputs) -> ToffeePuppetState {
        if inputs.isSleeping { return .sleeping }
        if inputs.isPlaying {
            if inputs.isSinging { return .singing }
            if inputs.isDancing { return .dancing }
            return .listening
        }
        if inputs.isPaused { return .paused }
        if inputs.mood == 1 { return .happy }
        return .idle
    }
}

/// Pure, time-driven pose calculator for Toffee's layered native SwiftUI puppet.
struct ToffeePuppetPose: Equatable, Sendable {
    enum Expression: Equatable, Sendable {
        case open
        case sleepy
        case happy
    }

    var expression: Expression
    var showHeadphones: Bool
    var showMicrophone: Bool
    var headOffsetY: CGFloat
    var headRotationDeg: Double
    var earLeftRotationDeg: Double
    var earRightRotationDeg: Double
    var bodyScaleY: CGFloat
    var bodyOffsetX: CGFloat
    var bodyOffsetY: CGFloat
    var frontPawLeftOffsetY: CGFloat
    var frontPawRightOffsetY: CGFloat
    var tailRotationDeg: Double
    var musicNotePhase: Double?
    var sleepZPhase: Double?

    static func evaluate(state: ToffeePuppetState, elapsed: TimeInterval, energy: Double) -> ToffeePuppetPose {
        let clampedEnergy = min(max(energy, 0.1), 1.0)
        let blinkWindow = elapsed.truncatingRemainder(dividingBy: 4.2)
        let isBlinking = blinkWindow >= 4.02 && blinkWindow <= 4.16

        switch state {
        case .idle:
            let breath = sin(elapsed * 2.1)
            let tail = sin(elapsed * 2.6)
            return ToffeePuppetPose(
                expression: isBlinking ? .sleepy : .open,
                showHeadphones: false,
                showMicrophone: false,
                headOffsetY: breath * 2.4,
                headRotationDeg: sin(elapsed * 1.1) * 2.2,
                earLeftRotationDeg: sin(elapsed * 2.1 - 0.5) * 2.5,
                earRightRotationDeg: -sin(elapsed * 2.1 - 0.5) * 2.5,
                bodyScaleY: 1.0 + breath * 0.015,
                bodyOffsetX: 0,
                bodyOffsetY: 0,
                frontPawLeftOffsetY: 0,
                frontPawRightOffsetY: 0,
                tailRotationDeg: tail * 6.5,
                musicNotePhase: nil,
                sleepZPhase: nil
            )

        case .listening:
            let speed = 4.2 + clampedEnergy * 1.4
            let beat = sin(elapsed * speed)
            let doubleBeat = abs(sin(elapsed * speed * 0.5))
            return ToffeePuppetPose(
                expression: isBlinking ? .sleepy : .open,
                showHeadphones: true,
                showMicrophone: false,
                headOffsetY: doubleBeat * 5.0,
                headRotationDeg: beat * 5.2,
                earLeftRotationDeg: sin(elapsed * speed - 0.6) * 4.5,
                earRightRotationDeg: sin(elapsed * speed - 0.6) * 4.5,
                bodyScaleY: 1.0 + doubleBeat * 0.022,
                bodyOffsetX: sin(elapsed * speed * 0.5) * 2.0,
                bodyOffsetY: doubleBeat * 2.5,
                frontPawLeftOffsetY: -max(0, beat) * 3.0,
                frontPawRightOffsetY: -max(0, -beat) * 3.0,
                tailRotationDeg: sin(elapsed * speed * 1.1) * 11.0,
                musicNotePhase: (elapsed * 0.45).truncatingRemainder(dividingBy: 1.0),
                sleepZPhase: nil
            )

        case .singing:
            let speed = 4.8
            let sway = sin(elapsed * speed)
            let bounce = abs(sin(elapsed * speed))
            return ToffeePuppetPose(
                expression: .happy,
                showHeadphones: false,
                showMicrophone: true,
                headOffsetY: -bounce * 4.5,
                headRotationDeg: sway * 6.5,
                earLeftRotationDeg: sin(elapsed * speed - 0.5) * 6.0,
                earRightRotationDeg: -sin(elapsed * speed - 0.5) * 6.0,
                bodyScaleY: 1.0 + bounce * 0.03,
                bodyOffsetX: sway * 2.5,
                bodyOffsetY: -bounce * 3.0,
                frontPawLeftOffsetY: sin(elapsed * speed) * 3.5,
                frontPawRightOffsetY: -bounce * 4.5,
                tailRotationDeg: sin(elapsed * speed * 1.4) * 14.0,
                musicNotePhase: (elapsed * 0.55).truncatingRemainder(dividingBy: 1.0),
                sleepZPhase: nil
            )

        case .dancing:
            let speed = 6.2
            let sway = sin(elapsed * speed * 0.5)
            let hop = abs(sin(elapsed * speed))
            return ToffeePuppetPose(
                expression: .happy,
                showHeadphones: true,
                showMicrophone: false,
                headOffsetY: -hop * 9.0,
                headRotationDeg: sway * 8.5,
                earLeftRotationDeg: sin(elapsed * speed - 0.4) * 8.0,
                earRightRotationDeg: sin(elapsed * speed + 0.4) * 8.0,
                bodyScaleY: 1.0 + hop * 0.04,
                bodyOffsetX: sway * 7.5,
                bodyOffsetY: -hop * 7.5,
                frontPawLeftOffsetY: -max(0, sin(elapsed * speed)) * 7.5,
                frontPawRightOffsetY: -max(0, -sin(elapsed * speed)) * 7.5,
                tailRotationDeg: sin(elapsed * speed * 1.5) * 18.0,
                musicNotePhase: (elapsed * 0.65).truncatingRemainder(dividingBy: 1.0),
                sleepZPhase: nil
            )

        case .sleeping:
            let slowBreath = sin(elapsed * 1.45)
            return ToffeePuppetPose(
                expression: .sleepy,
                showHeadphones: false,
                showMicrophone: false,
                headOffsetY: 6.5 + slowBreath * 2.6,
                headRotationDeg: -5.5 + sin(elapsed * 0.7) * 1.5,
                earLeftRotationDeg: 2.0,
                earRightRotationDeg: -2.0,
                bodyScaleY: 1.0 + slowBreath * 0.025,
                bodyOffsetX: 0,
                bodyOffsetY: 2.0,
                frontPawLeftOffsetY: 1.5,
                frontPawRightOffsetY: 1.5,
                tailRotationDeg: sin(elapsed * 0.8) * 1.5,
                musicNotePhase: nil,
                sleepZPhase: (elapsed * 0.32).truncatingRemainder(dividingBy: 1.0)
            )

        case .happy:
            let bounce = abs(sin(elapsed * 5.0))
            let tail = sin(elapsed * 7.2)
            return ToffeePuppetPose(
                expression: .happy,
                showHeadphones: false,
                showMicrophone: false,
                headOffsetY: -bounce * 6.0,
                headRotationDeg: sin(elapsed * 2.8) * 4.5,
                earLeftRotationDeg: sin(elapsed * 5.0 - 0.3) * 6.5,
                earRightRotationDeg: -sin(elapsed * 5.0 - 0.3) * 6.5,
                bodyScaleY: 1.0 + bounce * 0.03,
                bodyOffsetX: 0,
                bodyOffsetY: -bounce * 4.0,
                frontPawLeftOffsetY: -bounce * 4.0,
                frontPawRightOffsetY: -bounce * 4.0,
                tailRotationDeg: tail * 16.0,
                musicNotePhase: nil,
                sleepZPhase: nil
            )

        case .paused:
            let calmBreath = sin(elapsed * 1.8)
            return ToffeePuppetPose(
                expression: isBlinking ? .sleepy : .open,
                showHeadphones: true,
                showMicrophone: false,
                headOffsetY: calmBreath * 1.8,
                headRotationDeg: -1.5,
                earLeftRotationDeg: 0,
                earRightRotationDeg: 0,
                bodyScaleY: 1.0 + calmBreath * 0.012,
                bodyOffsetX: 0,
                bodyOffsetY: 0,
                frontPawLeftOffsetY: 0,
                frontPawRightOffsetY: 0,
                tailRotationDeg: sin(elapsed * 1.5) * 3.0,
                musicNotePhase: nil,
                sleepZPhase: nil
            )
        }
    }
}

/// Cute, battery-friendly native SwiftUI animated Shih Tzu mascot built around
/// Toffee's cohesive transparent character illustrations (`ToffeeHappyHeadphones`
/// and `ToffeeCozyIdle` in `Assets.xcassets`), synchronized with playback state.
struct ToffeeAnimatedMascotView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let inputs: ToffeeRiveInputs
    var size: CGFloat = 120

    @State private var animationAnchorDate = Date()

    private var puppetState: ToffeePuppetState {
        ToffeePuppetState.resolve(from: inputs)
    }

    private var shouldAnimate: Bool {
        scenePhase == .active && !reduceMotion
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAnimate)) { context in
            let elapsed = shouldAnimate
                ? max(0, context.date.timeIntervalSince(animationAnchorDate))
                : 0
            let pose = ToffeePuppetPose.evaluate(
                state: puppetState,
                elapsed: elapsed,
                energy: inputs.energy
            )

            puppetCanvas(pose: pose)
        }
        .frame(width: size, height: size)
        .onAppear {
            animationAnchorDate = .now
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.78), value: puppetState)
    }

    @ViewBuilder
    private func puppetCanvas(pose: ToffeePuppetPose) -> some View {
        let u = size / 500.0
        let isSinging = puppetState == .singing
        let showsMusicPose = pose.showHeadphones || pose.expression == .happy
        let hopLiftRatio = max(0, min(1, -pose.bodyOffsetY / 18.0))
        let squashX = max(0.94, min(1.06, 1.0 - (pose.bodyScaleY - 1.0) * 0.65))
        let motionScale = max(0.42, u)
        let dynamicOffsetX = pose.bodyOffsetX * motionScale * 0.85
        let dynamicOffsetY = (pose.bodyOffsetY * 1.15 + pose.headOffsetY * 0.65) * motionScale

        ZStack {
            // Grounding matte paper shadow that subtly softens during bounces
            Ellipse()
                .fill(Color.black.opacity(0.14 - hopLiftRatio * 0.04))
                .frame(width: size * 0.56, height: size * 0.09)
                .blur(radius: max(2, size * 0.025))
                .scaleEffect(1.0 - hopLiftRatio * 0.14)
                .offset(y: size * 0.41)

            ZStack {
                Image("ToffeeCozyIdle")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity((!isSinging && !showsMusicPose) ? 1 : 0)

                Image("ToffeeHappyHeadphones")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity((!isSinging && showsMusicPose) ? 1 : 0)

                Image("ToffeeSinging")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity(isSinging ? 1 : 0)
            }
            .frame(width: size * 0.90, height: size * 0.90)
            .scaleEffect(x: squashX, y: pose.bodyScaleY, anchor: .bottom)
            .rotationEffect(
                .degrees(pose.headRotationDeg * 0.9 + (puppetState == .sleeping ? -3.5 : 0)),
                anchor: .bottom
            )
            .offset(
                x: dynamicOffsetX,
                y: dynamicOffsetY
            )
            .opacity(puppetState == .sleeping ? 0.92 : 1.0)

            // Minimal ambient musical / sleepy accents (at medium/hero sizes)
            if size >= 52 {
                if let notePhase = pose.musicNotePhase {
                    Image(systemName: puppetState == .singing ? "music.quarternote.3" : "music.note")
                        .font(.system(size: max(11, size * 0.11), weight: .semibold))
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                        .opacity(sin(notePhase * .pi) * 0.88)
                        .position(
                            x: (392 + sin(notePhase * .pi * 2) * 10) * u,
                            y: (122 - notePhase * 40) * u
                        )
                        .allowsHitTesting(false)
                }

                if let sleepPhase = pose.sleepZPhase {
                    Text("z")
                        .font(.system(size: max(11, size * 0.12), weight: .semibold, design: .rounded))
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .opacity(sin(sleepPhase * .pi) * 0.78)
                        .position(
                            x: (368 + sin(sleepPhase * .pi * 2) * 8) * u,
                            y: (136 - sleepPhase * 36) * u
                        )
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

#if DEBUG
#Preview {
    HStack(spacing: 16) {
        ToffeeAnimatedMascotView(
            inputs: ToffeeMascotStateMapper.map(snapshot: PreviewFixtures.activePlayback, preferredMode: .listening),
            size: 110
        )
        ToffeeAnimatedMascotView(
            inputs: ToffeeMascotStateMapper.map(snapshot: PreviewFixtures.activePlayback, preferredMode: .singing),
            size: 110
        )
        ToffeeAnimatedMascotView(
            inputs: ToffeeMascotStateMapper.map(snapshot: .empty, context: .emptyState),
            size: 110
        )
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
#endif
