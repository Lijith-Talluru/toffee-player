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

/// Cute, battery-friendly native SwiftUI animated Shih Tzu mascot built from the
/// modular transparent Toffee character parts (`ToffeeParts` in `Assets.xcassets`).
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
        let baseScale = 0.72 * u

        ZStack {
            // 1. Back layer: tail & back paws
            partImage("ToffeePartTail", rawSize: CGSize(width: 160, height: 192), scale: baseScale)
                .rotationEffect(.degrees(pose.tailRotationDeg), anchor: UnitPoint(x: 0.16, y: 0.78))
                .position(x: (335 + pose.bodyOffsetX * 0.6) * u, y: (352 + pose.bodyOffsetY * 0.7) * u)

            partImage("ToffeePartBackPawLeft", rawSize: CGSize(width: 147, height: 163), scale: baseScale * 0.85)
                .position(x: (178 + pose.bodyOffsetX * 0.4) * u, y: 398 * u)

            partImage("ToffeePartBackPawRight", rawSize: CGSize(width: 147, height: 163), scale: baseScale * 0.85)
                .position(x: (322 + pose.bodyOffsetX * 0.4) * u, y: 398 * u)

            // 2. Fluffy torso
            partImage("ToffeePartBody", rawSize: CGSize(width: 299, height: 275), scale: baseScale)
                .scaleEffect(x: 1.0, y: pose.bodyScaleY, anchor: .bottom)
                .position(x: (250 + pose.bodyOffsetX) * u, y: (355 + pose.bodyOffsetY) * u)

            // 3. Head + floppy ears + expression + optional headphones moving together
            ZStack {
                partImage("ToffeePartEarLeft", rawSize: CGSize(width: 139, height: 217), scale: baseScale)
                    .rotationEffect(.degrees(pose.earLeftRotationDeg), anchor: .topTrailing)
                    .position(x: 152 * u, y: 246 * u)

                partImage("ToffeePartEarRight", rawSize: CGSize(width: 138, height: 218), scale: baseScale)
                    .rotationEffect(.degrees(pose.earRightRotationDeg), anchor: .topLeading)
                    .position(x: 348 * u, y: 246 * u)

                partImage("ToffeePartHead", rawSize: CGSize(width: 282, height: 335), scale: baseScale)
                    .position(x: 250 * u, y: 185 * u)

                expressionView(pose.expression, unit: u, scale: baseScale)

                if pose.showHeadphones {
                    Image("ToffeePartHeadphones")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 286 * baseScale * 1.34, height: 215 * baseScale * 1.14)
                        .position(x: 258 * u, y: 150 * u)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(pose.headRotationDeg), anchor: UnitPoint(x: 0.5, y: 0.52))
            .offset(x: pose.bodyOffsetX * u * 0.85, y: pose.headOffsetY * u)

            // 4. Front paws & optional singing microphone
            partImage("ToffeePartFrontPawLeft", rawSize: CGSize(width: 116, height: 161), scale: baseScale * 0.82)
                .position(x: (210 + pose.bodyOffsetX * 0.85) * u, y: (385 + pose.bodyOffsetY + pose.frontPawLeftOffsetY) * u)

            if pose.showMicrophone {
                partImage("ToffeePartMicrophone", rawSize: CGSize(width: 87, height: 183), scale: baseScale * 0.62)
                    .rotationEffect(.degrees(-18 + pose.headRotationDeg * 0.5))
                    .position(x: (306 + pose.bodyOffsetX * 0.85) * u, y: (302 + pose.bodyOffsetY + pose.frontPawRightOffsetY) * u)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))

                partImage("ToffeePartFrontPawRight", rawSize: CGSize(width: 122, height: 165), scale: baseScale * 0.82)
                    .rotationEffect(.degrees(-22))
                    .position(x: (296 + pose.bodyOffsetX * 0.85) * u, y: (364 + pose.bodyOffsetY + pose.frontPawRightOffsetY) * u)
            } else {
                partImage("ToffeePartFrontPawRight", rawSize: CGSize(width: 122, height: 165), scale: baseScale * 0.82)
                    .position(x: (290 + pose.bodyOffsetX * 0.85) * u, y: (385 + pose.bodyOffsetY + pose.frontPawRightOffsetY) * u)
            }

            // 5. Minimal ambient musical / sleepy accents (only at medium/hero sizes)
            if size >= 52 {
                if let notePhase = pose.musicNotePhase {
                    Image(systemName: "music.note")
                        .font(.system(size: max(11, size * 0.11), weight: .semibold))
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                        .opacity(sin(notePhase * .pi) * 0.85)
                        .position(
                            x: (385 + sin(notePhase * .pi * 2) * 10) * u,
                            y: (128 - notePhase * 42) * u
                        )
                        .allowsHitTesting(false)
                }

                if let sleepPhase = pose.sleepZPhase {
                    Text("z")
                        .font(.system(size: max(11, size * 0.12), weight: .semibold, design: .rounded))
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .opacity(sin(sleepPhase * .pi) * 0.78)
                        .position(
                            x: (356 + sin(sleepPhase * .pi * 2) * 8) * u,
                            y: (146 - sleepPhase * 38) * u
                        )
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private func expressionView(
        _ expression: ToffeePuppetPose.Expression,
        unit u: CGFloat,
        scale baseScale: CGFloat
    ) -> some View {
        switch expression {
        case .open:
            partImage("ToffeePartExprOpen", rawSize: CGSize(width: 169, height: 117), scale: baseScale * 0.96)
                .position(x: 250 * u, y: 224 * u)
        case .sleepy:
            partImage("ToffeePartExprSleepy", rawSize: CGSize(width: 163, height: 81), scale: baseScale * 0.96)
                .position(x: 250 * u, y: 198 * u)
        case .happy:
            partImage("ToffeePartExprHappy", rawSize: CGSize(width: 159, height: 135), scale: baseScale * 0.96)
                .position(x: 250 * u, y: 226 * u)
        }
    }

    private func partImage(_ name: String, rawSize: CGSize, scale: CGFloat) -> some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .frame(width: rawSize.width * scale, height: rawSize.height * scale)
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
