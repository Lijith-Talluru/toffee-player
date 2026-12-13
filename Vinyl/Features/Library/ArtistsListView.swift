import SwiftUI

struct ArtistsListView: View {
    let artists: [ArtistItem]

    var body: some View {
        List(artists) { artist in
            NavigationLink(value: artist) {
                HStack(spacing: ToffeeTheme.Spacing.md) {
                    ArtworkView(
                        artwork: artist.artwork,
                        mediaPersistentID: artist.mediaPersistentID,
                        localArtworkFileName: artist.localArtworkFileName,
                        title: artist.name,
                        size: 48,
                        cornerRadius: 24,
                        showVinylPlaceholder: false
                    )
                    Text(artist.name)
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(ToffeeTheme.Colors.background)
            .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
    }
}
