import SwiftUI

struct AlbumsGridView: View {
    let albums: [AlbumItem]
    var layoutMode: AlbumsLayoutMode = .grid
    var onPlayAlbum: ((AlbumItem) -> Void)? = nil

    private let columns = [
        GridItem(.flexible(), spacing: ToffeeTheme.Spacing.md),
        GridItem(.flexible(), spacing: ToffeeTheme.Spacing.md),
    ]

    var body: some View {
        Group {
            if layoutMode == .grid {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: ToffeeTheme.Spacing.lg) {
                        ForEach(albums) { album in
                            NavigationLink(value: album) {
                                VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                                    ArtworkView(
                                        artwork: album.artwork,
                                        mediaPersistentID: album.mediaPersistentID,
                                        localArtworkFileName: album.localArtworkFileName,
                                        title: album.title,
                                        size: 164,
                                        cornerRadius: ToffeeTheme.Radius.md
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(album.title)
                                            .font(ToffeeTypography.trackTitle)
                                            .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                            .lineLimit(1)
                                        Text(albumSubtitle(for: album))
                                            .font(ToffeeTypography.caption)
                                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .contextMenu { albumContextMenu(for: album) }
                        }
                    }
                    .padding(ToffeeTheme.Spacing.md)
                    .padding(.bottom, 84)
                }
            } else {
                List(albums) { album in
                    NavigationLink(value: album) {
                        HStack(spacing: ToffeeTheme.Spacing.md) {
                            ArtworkView(
                                artwork: album.artwork,
                                mediaPersistentID: album.mediaPersistentID,
                                localArtworkFileName: album.localArtworkFileName,
                                title: album.title,
                                size: 54,
                                cornerRadius: ToffeeTheme.Radius.sm
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(album.title)
                                    .font(ToffeeTypography.trackTitle)
                                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                    .lineLimit(1)
                                Text(albumSubtitle(for: album))
                                    .font(ToffeeTypography.caption)
                                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .listRowBackground(ToffeeTheme.Colors.background)
                    .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    .contextMenu { albumContextMenu(for: album) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
            }
        }
    }

    private func albumSubtitle(for album: AlbumItem) -> String {
        if let year = album.releaseYearText {
            return "\(album.artistName) · \(year)"
        }
        return album.artistName
    }

    @ViewBuilder
    private func albumContextMenu(for album: AlbumItem) -> some View {
        if let onPlayAlbum {
            Button {
                onPlayAlbum(album)
            } label: {
                Label("Play Album", systemImage: "play.fill")
            }
        }
    }
}
