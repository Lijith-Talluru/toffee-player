import Foundation
import SwiftData

/// Configures the SwiftData `ModelContainer` for Toffee Player's local persistence.
enum PersistenceController {
    static let schema = Schema([
        LocalPlaylist.self,
        LocalPlaylistTrack.self,
        OfflineTrack.self,
    ])

    @MainActor
    static let shared: ModelContainer = {
        do {
            return try makeContainer(inMemory: false)
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }()

    @MainActor
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
