import MusicKit
import SwiftUI
import UIKit

/// Renders MusicKit `Artwork`, custom `Data` cover art, `MPMediaItem` artwork by persistent ID,
/// or a quiet matte paper sleeve fallback.
struct ArtworkView: View {
    let artwork: Artwork?
    var imageData: Data? = nil
    var mediaPersistentID: UInt64? = nil
    var localArtworkFileName: String? = nil
    let title: String
    var size: CGFloat = 56
    var cornerRadius: CGFloat = ToffeeTheme.Radius.sm
    var showVinylPlaceholder: Bool = true

    @State private var loadedMediaImage: UIImage?
    @State private var loadedLocalImage: UIImage?

    var body: some View {
        Group {
            if let imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else if let loadedLocalImage {
                Image(uiImage: loadedLocalImage)
                    .resizable()
                    .scaledToFill()
            } else if let artwork {
                ArtworkImage(artwork, width: size, height: size)
                    .aspectRatio(contentMode: .fill)
            } else if let loadedMediaImage {
                Image(uiImage: loadedMediaImage)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholderView
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 0.75)
        }
        .task(id: localArtworkFileName) {
            guard imageData == nil, let localArtworkFileName else {
                loadedLocalImage = nil
                return
            }
            loadedLocalImage = OfflineMusicLibrary.artworkImage(forFileName: localArtworkFileName)
        }
        .task(id: mediaPersistentID) {
            guard artwork == nil, imageData == nil, localArtworkFileName == nil, let mediaPersistentID else {
                loadedMediaImage = nil
                return
            }
            let targetSize = CGSize(width: max(size * 2, 160), height: max(size * 2, 160))
            loadedMediaImage = MediaLibraryBridge.artworkImage(forMediaItemID: mediaPersistentID, size: targetSize)
        }
    }

    private var placeholderView: some View {
        ZStack {
            ToffeeTheme.Colors.cardSurface
            if showVinylPlaceholder {
                Circle()
                    .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                    .padding(size * 0.22)
                Image(systemName: "opticaldisc")
                    .font(.system(size: max(14, size * 0.30), weight: .light))
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText.opacity(0.75))
            } else {
                Text(String(title.prefix(1)).uppercased())
                    .font(.system(size: max(14, size * 0.34), weight: .semibold))
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            }
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        ArtworkView(artwork: nil, title: "Spaces", size: 64)
        ArtworkView(artwork: nil, title: "Nils", size: 64, cornerRadius: 32, showVinylPlaceholder: false)
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
