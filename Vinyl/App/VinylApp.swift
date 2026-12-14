import ActivityKit
import SwiftData
import SwiftUI
import UIKit

@main
struct VinylApp: App {
    @UIApplicationDelegateAdaptor(ToffeeAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var appState = AppState()
    private let dependencies = AppDependencies.liveShared
    private let modelContainer: ModelContainer

    init() {
        self.modelContainer = PersistenceController.shared
        ToffeeShortcutsProvider.updateAppShortcutParameters()
        Task { @MainActor in
            if !UserPreferences().liveActivityEnabled {
                for activity in Activity<ToffeePlaybackAttributes>.activities {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
            await OfflineMusicLibrary.shared.prepareLibrary()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(appState: appState, dependencies: dependencies)
                .onOpenURL { url in
                    appState.router.handleIncomingURL(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .background:
                        dependencies.playbackService.refreshFromSystemState(forceWidgetSync: true)
                    case .active:
                        if !AppGroupConfig.isAppGroupEnabled {
                            LocalLoopbackBridgeServer.shared.start()
                        }
                        dependencies.playbackService.refreshFromSystemState(forceWidgetSync: false)
                    default:
                        break
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}

final class ToffeeAppDelegate: NSObject, UIApplicationDelegate {
    func applicationWillTerminate(_ application: UIApplication) {
        LocalLoopbackBridgeServer.shared.update(snapshot: .idle, artworkData: nil)
        LocalLoopbackBridgeServer.shared.stop()
        let taskID = application.beginBackgroundTask(withName: "EndLiveActivities", expirationHandler: nil)
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached {
            for activity in Activity<ToffeePlaybackAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 1.5)
        if taskID != .invalid {
            application.endBackgroundTask(taskID)
        }
    }
}
