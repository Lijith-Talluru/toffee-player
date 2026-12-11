import SwiftData
import SwiftUI

@main
struct VinylApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var appState = AppState()
    private let dependencies = AppDependencies.liveShared
    private let modelContainer: ModelContainer

    init() {
        self.modelContainer = PersistenceController.shared
        ToffeeShortcutsProvider.updateAppShortcutParameters()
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
                        dependencies.playbackService.refreshFromSystemState(forceWidgetSync: false)
                    default:
                        break
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}
