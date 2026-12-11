import UIKit

/// Downsamples images before persisting to the shared App Group container so
/// `VinylWidget` stays well below WidgetKit's strict extension memory ceiling (~30 MB).
enum ImageDownsampler {
    static func jpegData(from image: UIImage, maxDimension: CGFloat = 360, quality: CGFloat = 0.82) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }

        let scale = min(maxDimension / max(size.width, size.height), 1.0)
        let targetSize = CGSize(width: floor(size.width * scale), height: floor(size.height * scale))

        let rendererFormat = UIGraphicsImageRendererFormat()
        rendererFormat.scale = 1.0
        rendererFormat.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: rendererFormat)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
