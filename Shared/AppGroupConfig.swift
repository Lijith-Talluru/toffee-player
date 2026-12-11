import Foundation

/// Central configuration for App Group sharing between `Vinyl` and `VinylWidget`.
///
/// When building under `Debug` with a Free Personal Team, `APP_GROUPS_ENABLED` is omitted
/// so Xcode does not require the restricted App Groups entitlement. When provisioned with
/// `DebugFullCapabilities` or `Release`, `APP_GROUPS_ENABLED` enables cross-process sharing.
public enum AppGroupConfig {
    public static let appGroupIdentifier = "group.com.personal.vinyl.player"
    public static let widgetKind = "com.personal.vinyl.widget.nowplaying"
    public static let controlWidgetKind = "com.personal.vinyl.control.playback"
    public static let deepLinkScheme = "vinyl"
    public static let nowPlayingDeepLinkURL = URL(string: "vinyl://nowplaying")!

    public static var isAppGroupEnabled: Bool {
        #if APP_GROUPS_ENABLED
        return true
        #else
        return false
        #endif
    }

    /// Returns the shared App Group container when enabled and provisioned,
    /// falling back to the local application support directory otherwise.
    public static func sharedContainerURL() -> URL {
        if isAppGroupEnabled,
           let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            return groupURL
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }
}
