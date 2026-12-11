import SwiftUI

/// Reusable editorial shelf with section title, optional trailing action, and horizontal scroll.
struct HorizontalShelfSection<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: VinylTheme.Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(VinylTypography.sectionTitle)
                        .foregroundStyle(VinylTheme.Colors.primaryText)
                    if let subtitle {
                        Text(subtitle)
                            .font(VinylTypography.caption)
                            .foregroundStyle(VinylTheme.Colors.secondaryText)
                    }
                }
                Spacer()
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .font(VinylTypography.artistSubtitle)
                        .foregroundStyle(VinylTheme.Colors.accent)
                }
            }
            .padding(.horizontal, VinylTheme.Spacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: VinylTheme.Spacing.md) {
                    content()
                }
                .scrollTargetLayout()
                .padding(.horizontal, VinylTheme.Spacing.md)
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }
}
