import SwiftUI

/// Tasteful presentation of Toffee, the sleepy Shih Tzu mascot, used only in
/// intentional brand moments (onboarding, empty states, loading, and About).
struct ToffeeMascotView: View {
    enum Style {
        case hero(size: CGFloat = 128)
        case badge(size: CGFloat = 40)
        case loading
    }

    let style: Style
    @State private var isBreathing = false

    var body: some View {
        switch style {
        case .hero(let size):
            logoImage(size: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.16), radius: 12, y: 5)

        case .badge(let size):
            logoImage(size: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 0.75)
                }

        case .loading:
            VStack(spacing: ToffeeTheme.Spacing.md) {
                logoImage(size: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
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

    private func logoImage(size: CGFloat) -> some View {
        Image("ToffeeLogo")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
    }
}

#Preview {
    VStack(spacing: 24) {
        ToffeeMascotView(style: .hero(size: 132))
        ToffeeMascotView(style: .badge(size: 40))
        ToffeeMascotView(style: .loading)
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
