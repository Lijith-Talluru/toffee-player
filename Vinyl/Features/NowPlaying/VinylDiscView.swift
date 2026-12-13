import MusicKit
import SwiftUI

/// High-craft vinyl record disc with Metal-cached concentric grooves,
/// stationary studio specular reflection, centered album artwork label,
/// minimal optional tonearm, and zero-state-write `TimelineView` rotation.
struct VinylDiscView: View {
    @Environment(\.scenePhase) private var scenePhase

    let artwork: Artwork?
    var mediaPersistentID: UInt64? = nil
    var localArtworkFileName: String? = nil
    let trackID: String
    let trackTitle: String
    let isPlaying: Bool
    var diameter: CGFloat = 296
    var showTonearm: Bool = false

    @State private var spinState = TurntableSpinState()

    init(
        artwork: Artwork?,
        mediaPersistentID: UInt64? = nil,
        localArtworkFileName: String? = nil,
        trackID: String = "",
        trackTitle: String,
        isPlaying: Bool,
        diameter: CGFloat = 296,
        showTonearm: Bool = false
    ) {
        self.artwork = artwork
        self.mediaPersistentID = mediaPersistentID
        self.localArtworkFileName = localArtworkFileName
        self.trackID = trackID.isEmpty ? trackTitle : trackID
        self.trackTitle = trackTitle
        self.isPlaying = isPlaying
        self.diameter = diameter
        self.showTonearm = showTonearm
    }

    private var shouldRunTimeline: Bool {
        isPlaying && scenePhase == .active
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !shouldRunTimeline)) { context in
            let currentAngle = spinState.angle(at: context.date)

            ZStack {
                // Soft ambient elevation shadow behind the record
                Circle()
                    .fill(Color.black.opacity(0.62))
                    .frame(width: diameter * 0.96, height: diameter * 0.96)
                    .blur(radius: diameter * 0.06)
                    .offset(y: diameter * 0.04)

                // Rotating vinyl platter (GPU-cached grooves + artwork label + spindle)
                ZStack {
                    StaticVinylGroovesLayer(diameter: diameter)
                    centerArtworkLabel
                        .frame(width: diameter * 0.40, height: diameter * 0.40)
                    centerSpindle
                }
                .rotationEffect(.degrees(currentAngle))
                .scaleEffect(isPlaying ? 1.0 : 0.985)
                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isPlaying)

                // Stationary studio lighting reflection overlay (does not rotate with disc)
                StaticSpecularOverlay(diameter: diameter)
                    .allowsHitTesting(false)

                if showTonearm {
                    VinylTonearmView(diameter: diameter, isEngaged: isPlaying)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: diameter, height: diameter)
        }
        .onAppear {
            syncSpinState(playing: isPlaying, active: scenePhase == .active)
        }
        .onChange(of: isPlaying) { _, playing in
            syncSpinState(playing: playing, active: scenePhase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            syncSpinState(playing: isPlaying, active: phase == .active)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vinyl record for \(trackTitle)")
        .accessibilityValue(isPlaying ? "Spinning" : "Paused")
    }

    private func syncSpinState(playing: Bool, active: Bool) {
        if playing && active {
            spinState.beginSpin(at: .now)
        } else {
            spinState.pauseSpin(at: .now)
        }
    }

    private var centerArtworkLabel: some View {
        ZStack {
            ArtworkView(
                artwork: artwork,
                mediaPersistentID: mediaPersistentID,
                localArtworkFileName: localArtworkFileName,
                title: trackTitle,
                size: diameter * 0.40,
                cornerRadius: diameter * 0.20,
                showVinylPlaceholder: false
            )
            .id(trackID)
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.92)),
                    removal: .opacity.combined(with: .scale(scale: 1.04))
                )
            )
            .animation(.easeInOut(duration: 0.35), value: trackID)

            Circle()
                .strokeBorder(Color.black.opacity(0.45), lineWidth: 2)
            Circle()
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                .padding(3)
        }
    }

    private var centerSpindle: some View {
        ZStack {
            Circle()
                .fill(VinylTheme.Colors.vinylSpindle)
                .frame(width: diameter * 0.052, height: diameter * 0.052)
            Circle()
                .fill(VinylTheme.Colors.background)
                .frame(width: diameter * 0.024, height: diameter * 0.024)
        }
        .shadow(color: .black.opacity(0.5), radius: 1, y: 1)
    }
}

/// Minimalist brushed-metal turntable tonearm that engages onto the grooves during playback
/// and retracts cleanly to its rest post when paused.
private struct VinylTonearmView: View {
    let diameter: CGFloat
    let isEngaged: Bool

    var body: some View {
        let pivotSize = diameter * 0.11
        let armLength = diameter * 0.44

        ZStack(alignment: .topTrailing) {
            Color.clear
                .frame(width: diameter, height: diameter)

            ZStack(alignment: .top) {
                // Tonearm tube + headshell
                VStack(spacing: 0) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.42),
                                    Color.white.opacity(0.18),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(3, diameter * 0.014), height: armLength)

                    // Headshell cartridge
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(VinylTheme.Colors.accent.opacity(0.9))
                        .frame(width: max(7, diameter * 0.032), height: max(12, diameter * 0.055))
                        .rotationEffect(.degrees(16))
                        .offset(x: -diameter * 0.01, y: -2)
                }
                .offset(y: pivotSize * 0.45)
                .rotationEffect(.degrees(isEngaged ? 24 : 3), anchor: .top)
                .animation(.spring(response: 0.55, dampingFraction: 0.78), value: isEngaged)

                // Tonearm pivot gimbal
                Circle()
                    .fill(VinylTheme.Colors.cardSurface)
                    .frame(width: pivotSize, height: pivotSize)
                    .overlay {
                        Circle()
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                        Circle()
                            .fill(VinylTheme.Colors.vinylSpindle)
                            .frame(width: pivotSize * 0.36, height: pivotSize * 0.36)
                    }
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
            }
            .offset(x: -diameter * 0.02, y: -diameter * 0.02)
        }
        .frame(width: diameter, height: diameter)
    }
}

/// GPU-cached static vinyl groove geometry so frames only rotate one texture.
private struct StaticVinylGroovesLayer: View {
    let diameter: CGFloat

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerRadius = size.width / 2
            let innerRadius = outerRadius * 0.42

            let outerRect = CGRect(origin: .zero, size: size)
            context.fill(
                Path(ellipseIn: outerRect),
                with: .color(VinylTheme.Colors.vinylBase)
            )

            context.stroke(
                Path(ellipseIn: outerRect.insetBy(dx: 1, dy: 1)),
                with: .color(Color.white.opacity(0.10)),
                lineWidth: 1.2
            )

            let ringCount = 34
            let step = (outerRadius - innerRadius) / CGFloat(ringCount)
            for index in 1..<ringCount {
                let radius = innerRadius + CGFloat(index) * step
                let rect = CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                let isTrackBreak = index % 9 == 0
                let opacity = isTrackBreak ? 0.11 : (index.isMultiple(of: 2) ? 0.045 : 0.022)
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(Color.white.opacity(opacity)),
                    lineWidth: isTrackBreak ? 1.1 : 0.55
                )
            }

            let runOutRadius = innerRadius * 1.03
            let runOutRect = CGRect(
                x: center.x - runOutRadius,
                y: center.y - runOutRadius,
                width: runOutRadius * 2,
                height: runOutRadius * 2
            )
            context.stroke(
                Path(ellipseIn: runOutRect),
                with: .color(Color.white.opacity(0.08)),
                lineWidth: 0.8
            )
        }
        .frame(width: diameter, height: diameter)
        .drawingGroup()
    }
}

/// Subtle stationary overhead studio reflection across the vinyl grooves.
private struct StaticSpecularOverlay: View {
    let diameter: CGFloat

    var body: some View {
        Circle()
            .fill(
                AngularGradient(
                    stops: [
                        .init(color: .white.opacity(0.00), location: 0.00),
                        .init(color: .white.opacity(0.08), location: 0.10),
                        .init(color: .white.opacity(0.01), location: 0.22),
                        .init(color: .white.opacity(0.00), location: 0.50),
                        .init(color: .white.opacity(0.06), location: 0.60),
                        .init(color: .white.opacity(0.00), location: 0.72),
                        .init(color: .white.opacity(0.00), location: 1.00),
                    ],
                    center: .center
                )
            )
            .frame(width: diameter, height: diameter)
            .mask {
                Circle()
                    .strokeBorder(lineWidth: diameter * 0.28)
            }
    }
}

#Preview("Playing With Tonearm") {
    VinylDiscView(artwork: nil, trackID: "1", trackTitle: "Says", isPlaying: true, showTonearm: true)
        .padding()
        .background(VinylTheme.Colors.background)
}

#Preview("Paused") {
    VinylDiscView(artwork: nil, trackID: "2", trackTitle: "Blue in Green", isPlaying: false, showTonearm: true)
        .padding()
        .background(VinylTheme.Colors.background)
}
