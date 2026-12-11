import SwiftUI

/// Clean editorial typography hierarchy inspired by Japanese print & Shiori's matte minimalism.
enum ToffeeTypography {
    static let largeTitle = Font.system(.largeTitle, design: .default, weight: .bold)
    static let brandWordmark = Font.system(size: 22, weight: .semibold, design: .default)
    static let sectionTitle = Font.system(.title3, design: .default, weight: .semibold)
    static let trackTitleLarge = Font.system(size: 22, weight: .semibold, design: .default)
    static let trackTitle = Font.system(.body, design: .default, weight: .medium)
    static let artistSubtitle = Font.system(.subheadline, design: .default, weight: .regular)
    static let caption = Font.system(.caption, design: .default, weight: .regular)
    static let microLabel = Font.system(size: 10, weight: .semibold, design: .default)
    static let monoTime = Font.system(.caption, design: .monospaced, weight: .medium).monospacedDigit()
}

typealias VinylTypography = ToffeeTypography
