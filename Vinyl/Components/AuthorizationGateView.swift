import SwiftUI
import UIKit

/// Minimalist Apple Music onboarding & authorization card featuring Toffee.
struct AuthorizationGateView: View {
    let authorizationState: MusicAuthorizationState
    let onRequestAuthorization: () -> Void

    var body: some View {
        VStack(spacing: ToffeeTheme.Spacing.lg) {
            ToffeeRiveMascotView(
                snapshot: .empty,
                context: .onboarding,
                size: 132,
                fallbackStyle: .hero(size: 132)
            )

            VStack(spacing: ToffeeTheme.Spacing.sm) {
                Text(titleText)
                    .font(ToffeeTypography.sectionTitle)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    .multilineTextAlignment(.center)

                Text(subtitleText)
                    .font(ToffeeTypography.artistSubtitle)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, ToffeeTheme.Spacing.md)
            }

            if authorizationState == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("Open iOS Settings")
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                        .padding(.horizontal, ToffeeTheme.Spacing.lg)
                        .padding(.vertical, 12)
                        .background(ToffeeTheme.Colors.accent, in: Capsule())
                }
            } else if authorizationState == .notDetermined {
                Button(action: onRequestAuthorization) {
                    Text("Connect Apple Music")
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                        .padding(.horizontal, ToffeeTheme.Spacing.lg)
                        .padding(.vertical, 12)
                        .background(ToffeeTheme.Colors.accent, in: Capsule())
                }
            }
        }
        .padding(ToffeeTheme.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: ToffeeTheme.Radius.lg, style: .continuous)
                .fill(ToffeeTheme.Colors.elevatedSurface)
                .overlay {
                    RoundedRectangle(cornerRadius: ToffeeTheme.Radius.lg, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                }
        )
    }

    private var titleText: String {
        switch authorizationState {
        case .notDetermined: return "Welcome to Toffee Player"
        case .denied: return "Apple Music Access Denied"
        case .restricted: return "Apple Music Restricted"
        case .authorized: return "Connected"
        }
    }

    private var subtitleText: String {
        switch authorizationState {
        case .notDetermined:
            return "Grant access to your Apple Music library to browse albums, artists, and playlists in a quiet, matte listening space."
        case .denied:
            return "Allow Media & Apple Music access in Settings so Toffee Player can display and play your library."
        case .restricted:
            return "Media & Apple Music access is restricted on this device by Screen Time or device policy."
        case .authorized:
            return "Apple Music is connected."
        }
    }
}

#Preview {
    AuthorizationGateView(authorizationState: .notDetermined, onRequestAuthorization: {})
        .padding()
        .background(ToffeeTheme.Colors.background)
}
