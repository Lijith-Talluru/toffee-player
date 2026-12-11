import SwiftUI

/// Tasteful presentation of Toffee, the sleepy Shih Tzu mascot, used in
/// intentional brand moments (onboarding, empty states, loading, Home header, and About).
struct ToffeeMascotView: View {
    enum Style {
        case hero(size: CGFloat = 128, includeWordmark: Bool = true)
        case badge(size: CGFloat = 44)
        case loading
    }

    let style: Style
    @State private var isBreathing = false

    var body: some View {
        switch style {
        case .hero(let size, let includeWordmark):
            Image(includeWordmark ? "ToffeeLogo" : "ToffeeMascot")
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.10), radius: 10, y: 4)

        case .badge(let size):
            Image("ToffeeMascot")
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 0.75)
                }

        case .loading:
            VStack(spacing: ToffeeTheme.Spacing.md) {
                Image("ToffeeMascot")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                    }
                    .scaleEffect(isBreathing ? 1.03 : 0.97)
                    .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: isBreathing)
                    .onAppear { isBreathing = true }

                Text("Listening quietly...")
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            }
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        ToffeeMascotView(style: .hero(size: 132))
        ToffeeMascotView(style: .badge(size: 44))
        ToffeeMascotView(style: .loading)
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
