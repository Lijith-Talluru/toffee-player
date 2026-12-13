import SwiftUI
import UIKit

/// Strict monochromatic matte design system for Toffee Player.
/// Light mode uses warm Japanese paper (#F8F7F3 / #EEECE5) with matte black (#111111) ink.
/// Dark mode uses matte black (#111111) and deep charcoal (#1A1A1A) with warm white (#F8F7F3) ink.
/// Toffee's cream and warm brown fur tones serve as the sole subtle accent.
enum ToffeeTheme {
    enum Colors {
        // Adaptive primary matte surfaces (warm Japanese washi paper in light; matte ink in dark)
        static let background = adaptive(
            light: UIColor(red: 0.953, green: 0.929, blue: 0.886, alpha: 1), // #F3EDE2 Warm Washi Paper
            dark: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1)   // #111111 Matte Black
        )
        static let elevatedSurface = adaptive(
            light: UIColor(red: 0.918, green: 0.886, blue: 0.827, alpha: 1), // #EAE2D3 Tactile Linen
            dark: UIColor(red: 0.102, green: 0.102, blue: 0.102, alpha: 1)   // #1A1A1A Deep Charcoal
        )
        static let cardSurface = adaptive(
            light: UIColor(red: 0.980, green: 0.969, blue: 0.945, alpha: 1), // #FAF7F1 Soft Cream Paper
            dark: UIColor(red: 0.133, green: 0.133, blue: 0.133, alpha: 1)   // #222222 Matte Card
        )
        static let hairline = adaptive(
            light: UIColor(red: 0.102, green: 0.094, blue: 0.082, alpha: 0.13), // Crisp sumi-ink rule
            dark: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 0.10)
        )

        // Adaptive typography ink
        static let primaryText = adaptive(
            light: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1), // #111111 Matte Black
            dark: UIColor(red: 0.973, green: 0.969, blue: 0.953, alpha: 1)   // #F8F7F3 Warm White
        )
        static let secondaryText = adaptive(
            light: UIColor(red: 0.400, green: 0.400, blue: 0.400, alpha: 1), // Soft Charcoal
            dark: UIColor(red: 0.600, green: 0.600, blue: 0.600, alpha: 1)   // #999999 Soft Grey
        )
        static let tertiaryText = adaptive(
            light: UIColor(red: 0.600, green: 0.600, blue: 0.600, alpha: 1), // #999999 Soft Grey
            dark: UIColor(red: 0.420, green: 0.420, blue: 0.420, alpha: 1)
        )

        // Toffee fur accents (the only non-monochrome accent across the app)
        static let accent = adaptive(
            light: UIColor(red: 0.490, green: 0.353, blue: 0.243, alpha: 1), // #7D5A3E Toffee Brown
            dark: UIColor(red: 0.902, green: 0.831, blue: 0.737, alpha: 1)   // #E6D4BC Toffee Cream
        )
        static let accentContrast = adaptive(
            light: UIColor(red: 0.973, green: 0.969, blue: 0.953, alpha: 1), // #F8F7F3
            dark: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1)   // #111111
        )
        static let toffeeCream = Color(red: 0.902, green: 0.831, blue: 0.737) // #E6D4BC
        static let toffeeBrown = Color(red: 0.490, green: 0.353, blue: 0.243) // #7D5A3E
        static let destructive = Color(red: 0.780, green: 0.270, blue: 0.255)

        // Tactile vinyl disc tones (always dark matte pressing)
        static let vinylBase = Color(red: 0.067, green: 0.067, blue: 0.067) // #111111
        static let vinylGrooveHighlight = Color.white.opacity(0.065)
        static let vinylGrooveShadow = Color.black.opacity(0.65)
        static let vinylSpindle = Color(red: 0.82, green: 0.79, blue: 0.74)

        private static func adaptive(light: UIColor, dark: UIColor) -> Color {
            Color(UIColor { traits in
                traits.userInterfaceStyle == .dark ? dark : light
            })
        }
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 44
    }

    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let lg: CGFloat = 14
        static let xl: CGFloat = 20
    }
}

typealias VinylTheme = ToffeeTheme
