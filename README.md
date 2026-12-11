# Toffee Player — Personal Apple Music Player for iOS

A quiet, matte monochromatic native iOS music player inspired by Shiori's Japanese minimalist design language and featuring Toffee the sleepy Shih Tzu mascot, built for **iOS 18.0+** with `MusicKit`, `WidgetKit`, `AppIntents`, `MediaPlayer`, and `SwiftData`.

## Current Progress
- **Architecture & Setup**: XcodeGen (`project.yml`), Free Personal Team vs Full Capabilities configs, `MusicKit` + `WidgetKit` + `SwiftData` — **Complete**
- **Toffee Player Design System**: Strict matte monochrome (`#111111`, `#1A1A1A`, `#F8F7F3`, `#EEECE5`, `#999999`) with Light & Dark appearance support, Toffee cream/brown fur accents, and `Sleepy Shih Tzu Music Player.png` integrated as AppIcon & brand mascot — **Complete**
- **Screens**: `Home`, `Search` (with Search History & Toffee empty state), `Library` (Albums Grid/List + release year, `AlbumDetailView`, `ArtistDetailView` with discography & popular tracks, `Playlists` with custom cover artwork), `NowPlaying` (Vinyl Disc + Album Sleeve toggle, Queue sheet, System Volume), and `Settings` — **Complete**
- **WidgetKit, Dynamic Island & Action Button**: Small/Medium/Large Light & Dark Home Screen widgets, iOS 18 Control Center toggle, `ActivityKit` Dynamic Island & Lock Screen Live Activity (`NSSupportsLiveActivities`), and `AppIntents` / `AppShortcutsProvider` for Siri, Shortcuts, and Action Button — **Complete**
- **Rive Mascot Pipeline (`RiveAssets/` + `RiveRuntime`)**: Multi-layer vector rig (`RiveAssets/ToffeeCharacter/toffee_rig.svg`), transparent Widget/Dynamic Island PNGs, step-by-step Rive rigging/State Machine guide (`RiveAssets/README_RIVE_WORKFLOW.md`), `RiveRuntime` SPM dependency in `project.yml`, `ToffeeRiveMascotView`, and `ToffeeMascotStateMapper` — **Ready for Rive `.riv` Export**

See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) for the complete Windows → GitHub → Mac XcodeGen → iPhone 17 Pro signing and installation walkthrough.

## Mac Build Instructions (XcodeGen)

Because development happens primarily on Windows and compilation happens on a borrowed Mac, the Xcode project is generated deterministically from `project.yml`.

1. Install XcodeGen once on the Mac:
   ```bash
   brew install xcodegen
   ```
2. Clone or pull the repository on the Mac and generate `Vinyl.xcodeproj`:
   ```bash
   xcodegen generate
   open Vinyl.xcodeproj
   ```
3. In Xcode:
   - Use the default **`Vinyl`** scheme (`Debug` configuration) first—it uses `Vinyl-Personal.entitlements` (no App Groups entitlement) so a **Free Apple Personal Team** can build and sign both `Vinyl` and `VinylWidget`.
   - Select your Apple Account under **Signing & Capabilities** for `Vinyl`, `VinylWidget`, and `VinylTests`, and set unique bundle identifiers if Xcode requests them.
   - Switch to **`Vinyl-FullCapabilities`** (`DebugFullCapabilities`) once App Groups and MusicKit App Services are provisioned.

## Notes on Real-Device Testing
- `MusicKit` library queries and Apple Music playback **do not run in the iOS Simulator** and require testing on a physical iPhone (e.g., iPhone 17 Pro) with an active Apple Music subscription.
- App Groups (`com.apple.security.application-groups`) and MusicKit App ID services require verification on the Mac/iPhone to confirm whether your Apple account can provision them or requires an Apple Developer Program membership.

## Physical Device QA Checklist (iPhone 17 Pro)

1. **Unit Tests (Mac Simulator)**:
   - Run `Cmd+U` in Xcode (or `xcodebuild test -scheme Vinyl -destination 'platform=iOS Simulator,name=iPhone 16 Pro'`) to verify `VinylTests` pass.
2. **Provisioning Gate (`Device Diagnostics` on Home)**:
   - Open Vinyl → tap top-right waveform icon → confirm `MusicAuthorization`, `MusicSubscription`, `App Group Container`, and `Run MusicKit Probes`.
3. **MusicKit Library & Search**:
   - Verify Recently Played, Recently Added, Songs, Albums, Artists, and Library Playlists populate.
   - Verify Search filters Songs, Albums, Artists, and Library Playlists.
4. **Vinyl Player & Animations**:
   - Play a track, open Now Playing, verify smooth 120Hz disc spin & tonearm engagement, pause at any angle, resume with zero jump, and scrub elapsed/remaining time.
5. **Custom Playlists (SwiftData)**:
   - Create, rename, add songs, drag-to-reorder, delete a song, play entire playlist, force-quit and relaunch to confirm persistence.
6. **Background Audio, Lock Screen & Interruptions**:
   - Lock iPhone while playing: verify audio continues, Lock Screen shows title/artist/artwork, and Lock Screen Play/Pause/Next/Previous respond.
   - Test incoming call / Siri interruption and AirPods disconnect.
7. **WidgetKit & Control Center** *(requires App Groups provisioned)*:
   - Add Small, Medium, and Large Vinyl widgets in Light & Dark modes.
   - Verify artwork + title + artist update on track change, Play/Pause & Next `AudioPlaybackIntent` buttons control playback, and tapping opens Now Playing (`vinyl://nowplaying`).
