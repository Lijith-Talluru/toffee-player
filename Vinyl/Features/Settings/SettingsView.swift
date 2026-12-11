import SwiftUI

struct SettingsView: View {
    @Bindable var preferences: UserPreferences
    let authService: any AuthorizationServicing
    let musicService: any MusicServicing

    @State private var isShowingDiagnostics = false

    private var appVersionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    Picker("Theme", selection: $preferences.appearanceMode) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section("Playback Preferences") {
                    Picker("Now Playing View", selection: $preferences.nowPlayingStyle) {
                        ForEach(NowPlayingDisplayStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }

                    Picker("Toffee Mascot Mood", selection: $preferences.mascotMode) {
                        ForEach(ToffeeMascotMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    Toggle("Haptic Feedback", isOn: $preferences.hapticsEnabled)
                        .tint(ToffeeTheme.Colors.accent)
                }

                Section {
                    Toggle("Dynamic Island Live Activity", isOn: $preferences.liveActivityEnabled)
                        .tint(ToffeeTheme.Colors.accent)
                } header: {
                    Text("Apple Ecosystem")
                } footer: {
                    Text("Assign Toffee Player actions (Play/Pause, Next, Previous, Shuffle, Repeat, Play Playlist) to your iPhone Action Button in Settings → Action Button → Shortcut → Toffee Player.")
                }

                Section("Audio & Library") {
                    Button {
                        isShowingDiagnostics = true
                    } label: {
                        HStack {
                            Label("Audio & Device Diagnostics", systemImage: "waveform")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                        }
                    }
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)

                    Toggle("Show Recently Played on Home", isOn: $preferences.showRecentlyPlayed)
                        .tint(ToffeeTheme.Colors.accent)

                    Toggle("Show Favourite Tracks on Home", isOn: $preferences.showFavouriteTracks)
                        .tint(ToffeeTheme.Colors.accent)

                    if !preferences.searchHistory.isEmpty {
                        Button("Clear Search History", role: .destructive) {
                            preferences.clearSearchHistory()
                        }
                    }
                }

                Section("About Toffee Player") {
                    VStack(spacing: ToffeeTheme.Spacing.md) {
                        ToffeeMascotView(style: .hero(size: 100))

                        VStack(spacing: 4) {
                            Text("Toffee Player")
                                .font(ToffeeTypography.sectionTitle)
                                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            Text("Version \(appVersionText)")
                                .font(ToffeeTypography.monoTime)
                                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        }

                        Text("A quiet, matte monochromatic Apple Music player crafted for personal listening.")
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, ToffeeTheme.Spacing.md)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ToffeeTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
            .sheet(isPresented: $isShowingDiagnostics) {
                ProvisioningDiagnosticsView(
                    authService: authService,
                    musicService: musicService
                )
            }
        }
    }
}

#if DEBUG
#Preview {
    SettingsView(
        preferences: UserPreferences(),
        authService: PreviewAuthorizationService(),
        musicService: PreviewMusicService()
    )
}
#endif
