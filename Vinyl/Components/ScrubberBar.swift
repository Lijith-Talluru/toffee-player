import SwiftUI

/// Tactile playback scrubber with live drag preview and tabular elapsed/remaining timestamps.
struct ScrubberBar: View {
    let elapsed: TimeInterval
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void

    @State private var isDragging = false
    @State private var dragFraction: Double = 0

    private var activeFraction: Double {
        if isDragging { return dragFraction }
        guard duration > 0 else { return 0 }
        return min(max(elapsed / duration, 0), 1)
    }

    private var displayedElapsed: TimeInterval {
        isDragging ? dragFraction * duration : elapsed
    }

    private var displayedRemaining: TimeInterval {
        max(0, duration - displayedElapsed)
    }

    var body: some View {
        VStack(spacing: VinylTheme.Spacing.xs) {
            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                let fillWidth = width * activeFraction

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(ToffeeTheme.Colors.secondaryText.opacity(0.24))
                        .frame(height: isDragging ? 6 : 4)

                    Capsule()
                        .fill(ToffeeTheme.Colors.accent)
                        .frame(width: max(0, fillWidth), height: isDragging ? 6 : 4)

                    Circle()
                        .fill(ToffeeTheme.Colors.primaryText)
                        .frame(width: isDragging ? 14 : 10, height: isDragging ? 14 : 10)
                        .offset(x: max(0, min(width - (isDragging ? 14 : 10), fillWidth - (isDragging ? 7 : 5))))
                }
                .frame(height: 24)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration > 0 else { return }
                            isDragging = true
                            dragFraction = min(max(value.location.x / width, 0), 1)
                        }
                        .onEnded { value in
                            guard duration > 0 else {
                                isDragging = false
                                return
                            }
                            let finalFraction = min(max(value.location.x / width, 0), 1)
                            isDragging = false
                            onSeek(finalFraction * duration)
                        }
                )
            }
            .frame(height: 24)

            HStack {
                Text(TimeFormatting.formatDuration(displayedElapsed))
                Spacer()
                Text(TimeFormatting.formatRemaining(displayedRemaining))
            }
            .font(VinylTypography.monoTime)
            .foregroundStyle(isDragging ? VinylTheme.Colors.primaryText : VinylTheme.Colors.secondaryText)
        }
        .animation(.easeOut(duration: 0.12), value: isDragging)
    }
}

#Preview {
    ScrubberBar(elapsed: 142, duration: 500, onSeek: { _ in })
        .padding()
        .background(VinylTheme.Colors.background)
}
