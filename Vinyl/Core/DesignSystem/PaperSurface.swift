import SwiftUI
import UIKit

/// Tactile Japanese washi paper canvas combining a warm paper tone with a lightweight,
/// statically cached tileable cotton-fiber grain overlay (zero per-frame CPU overhead).
struct ToffeePaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            ToffeeTheme.Colors.background

            if let tile = PaperGrainCache.sharedTile {
                Image(uiImage: tile)
                    .resizable(resizingMode: .tile)
                    .opacity(colorScheme == .dark ? 0.032 : 0.065)
                    .blendMode(colorScheme == .dark ? .screen : .multiply)
                    .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

private enum PaperGrainCache {
    static let sharedTile: UIImage? = makeGrainTile(dimension: 128)

    private static func makeGrainTile(dimension: Int) -> UIImage? {
        let size = CGSize(width: dimension, height: dimension)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false

        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cg = context.cgContext
            var state: UInt64 = 0x546F_6666_6565 // deterministic seed

            func nextByte() -> UInt8 {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return UInt8((state >> 32) & 0xFF)
            }

            for y in 0..<dimension {
                for x in 0..<dimension {
                    let v = nextByte()
                    if v < 36 {
                        cg.setFillColor(UIColor(white: 0.25, alpha: CGFloat(36 - v) / 110.0).cgColor)
                        cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
                    } else if v > 224 {
                        cg.setFillColor(UIColor(white: 0.98, alpha: CGFloat(v - 224) / 140.0).cgColor)
                        cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
            }

            // Subtle short horizontal/diagonal cotton fibers
            cg.setLineWidth(0.75)
            for _ in 0..<24 {
                let x = CGFloat(nextByte()) * 0.5
                let y = CGFloat(nextByte()) * 0.5
                let dx = CGFloat(Int(nextByte() % 11) - 5)
                let dy = CGFloat(Int(nextByte() % 5) - 2)
                cg.setStrokeColor(UIColor(white: 0.35, alpha: 0.14).cgColor)
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x + dx, y: y + dy))
                cg.strokePath()
            }
        }
    }
}
