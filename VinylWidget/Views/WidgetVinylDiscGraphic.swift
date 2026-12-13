import SwiftUI
import UIKit

/// Static vinyl record graphic optimized for WidgetKit rendering in both Light and Dark modes.
struct WidgetVinylDiscGraphic: View {
    let artworkData: Data?
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.067, green: 0.067, blue: 0.067))

            ForEach(0..<10, id: \.self) { index in
                let inset = diameter * (0.045 + CGFloat(index) * 0.026)
                Circle()
                    .strokeBorder(
                        Color.white.opacity(index.isMultiple(of: 3) ? 0.11 : 0.045),
                        lineWidth: 0.7
                    )
                    .padding(inset)
            }

            Circle()
                .fill(
                    AngularGradient(
                        stops: [
                            .init(color: .clear, location: 0.00),
                            .init(color: .white.opacity(0.10), location: 0.11),
                            .init(color: .clear, location: 0.24),
                            .init(color: .clear, location: 0.50),
                            .init(color: .white.opacity(0.08), location: 0.62),
                            .init(color: .clear, location: 0.75),
                            .init(color: .clear, location: 1.00),
                        ],
                        center: .center
                    )
                )

            centerArtwork
                .frame(width: diameter * 0.42, height: diameter * 0.42)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Color.black.opacity(0.45), lineWidth: 1.5)
                }

            Circle()
                .fill(Color(red: 0.82, green: 0.79, blue: 0.74))
                .frame(width: diameter * 0.065, height: diameter * 0.065)
                .overlay {
                    Circle()
                        .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                        .frame(width: diameter * 0.032, height: diameter * 0.032)
                }
        }
        .frame(width: diameter, height: diameter)
        .overlay {
            Circle()
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
        }
    }

    @ViewBuilder
    private var centerArtwork: some View {
        if let artworkData, let uiImage = UIImage(data: artworkData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            Image("ToffeeMascot")
                .resizable()
                .scaledToFill()
        }
    }
}

/// Square album sleeve featuring Happy Toffee mascot as hero when idle,
/// or crisp album art paired with a Happy Toffee corner companion badge when active.
struct WidgetAlbumSleeveView: View {
    @Environment(\.colorScheme) private var colorScheme
    let artworkData: Data?
    let size: CGFloat
    var cornerRadius: CGFloat = 12
    var showCompanionBadge: Bool = true

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let artworkData, let uiImage = UIImage(data: artworkData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        colorScheme == .dark
                            ? Color(red: 0.133, green: 0.133, blue: 0.133)
                            : Color(red: 0.980, green: 0.969, blue: 0.945)
                        Image("ToffeeMascot")
                            .resizable()
                            .scaledToFit()
                            .padding(size * 0.06)
                    }
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.14) : Color(red: 0.102, green: 0.094, blue: 0.082).opacity(0.14),
                        lineWidth: 1
                    )
            }

            if showCompanionBadge, artworkData != nil {
                Image("ToffeeMascot")
                    .resizable()
                    .scaledToFill()
                    .frame(width: max(22, size * 0.34), height: max(22, size * 0.34))
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .strokeBorder(
                                colorScheme == .dark ? Color(red: 0.067, green: 0.067, blue: 0.067) : Color(red: 0.953, green: 0.929, blue: 0.886),
                                lineWidth: 2
                            )
                    }
                    .offset(x: 4, y: 4)
            }
        }
    }
}

enum WidgetPalette {
    static func primaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.973, green: 0.969, blue: 0.953) : Color(red: 0.067, green: 0.067, blue: 0.067)
    }

    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.600, green: 0.600, blue: 0.600) : Color(red: 0.420, green: 0.392, blue: 0.357)
    }

    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.902, green: 0.831, blue: 0.737) : Color(red: 0.490, green: 0.353, blue: 0.243)
    }

    static func controlBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color(red: 0.102, green: 0.094, blue: 0.082).opacity(0.08)
    }
}
