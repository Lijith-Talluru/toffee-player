import ActivityKit
import MusicKit
import SwiftUI

/// On-device diagnostic sheet to verify Free Personal Team vs Full Capabilities
/// provisioning (MusicKit authorization, subscription, App Groups, and live API probes).
struct ProvisioningDiagnosticsView: View {
    @Environment(\.dismiss) private var dismiss
    let authService: any AuthorizationServicing
    let musicService: any MusicServicing

    @State private var libraryProbeResult: String = "Not tested"
    @State private var catalogProbeResult: String = "Not tested"
    @State private var isProbing = false

    private var appGroupContainerAvailable: Bool {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroupConfig.appGroupIdentifier
        ) != nil
    }

    private var audioDiagnostics: AudioSessionCoordinator.DiagnosticsSnapshot {
        AudioSessionCoordinator().currentDiagnostics()
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Build & Entitlements") {
                    row("Bundle ID", value: Bundle.main.bundleIdentifier ?? "Unknown")
                    row("Offline Library", value: "\(OfflineMusicLibrary.shared.fetchPlayableTracks().count) tracks")
                    row("App Groups Flag", value: AppGroupConfig.isAppGroupEnabled ? "Enabled" : "Disabled (Personal Team)")
                    row(
                        "Widget Live Sync",
                        value: appGroupContainerAvailable
                            ? "Active (App Groups)"
                            : "Loopback Bridge (127.0.0.1:\(LocalLoopbackBridgeServer.shared.activePort))"
                    )
                }

                Section("MusicKit Status") {
                    row("Authorization", value: authService.authorizationState.rawValue)
                    row(
                        "Apple Music Catalog",
                        value: authService.subscriptionCapabilities.canPlayCatalogContent ? "Playable" : "Unavailable"
                    )
                    row(
                        "Cloud Library",
                        value: authService.subscriptionCapabilities.hasCloudLibraryEnabled ? "Enabled" : "Disabled"
                    )

                    if MusicAuthorization.currentStatus != .authorized {
                        Button("Connect Optional Apple Music Library") {
                            Task {
                                _ = await authService.requestAuthorization()
                            }
                        }
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                    }
                }

                Section("Live Device Probes") {
                    row("Library Request", value: libraryProbeResult)
                    row("Catalog Search", value: catalogProbeResult)

                    Button {
                        Task { await runLiveProbes() }
                    } label: {
                        HStack {
                            Text(isProbing ? "Running Probes..." : "Run MusicKit Probes")
                            Spacer()
                            if isProbing {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isProbing)
                    .foregroundStyle(VinylTheme.Colors.accent)
                }

                Section("Audio Session & Background Sync") {
                    row("Audio Category", value: audioDiagnostics.category)
                    row("Background Audio Mode", value: audioDiagnostics.hasAudioBackgroundMode ? "Configured" : "Missing")
                    row(
                        "Output Route",
                        value: audioDiagnostics.outputRouteNames.isEmpty
                            ? "None"
                            : audioDiagnostics.outputRouteNames.joined(separator: ", ")
                    )
                    row("Shared Widget Title", value: SharedNowPlayingStore.shared.loadSnapshot().title)
                }

                Section("Dynamic Island & Live Activities") {
                    row(
                        "Live Activities Allowed",
                        value: ActivityAuthorizationInfo().areActivitiesEnabled ? "Enabled" : "Disabled"
                    )
                    row(
                        "Active Live Activities",
                        value: "\(Activity<ToffeePlaybackAttributes>.activities.count)"
                    )
                }
            }
            .navigationTitle("Device Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func row(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(VinylTheme.Colors.primaryText)
            Spacer()
            Text(value)
                .font(VinylTypography.caption)
                .foregroundStyle(VinylTheme.Colors.secondaryText)
                .multilineTextAlignment(.trailing)
        }
    }

    private func runLiveProbes() async {
        isProbing = true
        defer { isProbing = false }

        await authService.refreshStatus()

        do {
            let songs = try await musicService.fetchLibrarySongs(limit: 1)
            libraryProbeResult = songs.isEmpty ? "OK (0 songs)" : "OK (\(songs[0].title))"
        } catch {
            libraryProbeResult = "Error: \(error.localizedDescription)"
        }

        do {
            var request = MusicCatalogSearchRequest(term: "Miles Davis", types: [Song.self])
            request.limit = 1
            let response = try await request.response()
            catalogProbeResult = response.songs.first.map { "OK (\($0.title))" } ?? "OK (0 hits)"
        } catch {
            catalogProbeResult = "Error: \(error.localizedDescription)"
        }
    }
}
