# Mac Xcode Signing & iPhone 17 Pro Installation Guide

This guide walks you through taking **Vinyl** from your Windows 11 laptop, generating the native Xcode project on a borrowed Mac, signing it, and installing it directly onto your **iPhone 17 Pro** without App Store publication.

---

## Step 1: Push Code to GitHub (Windows 11)

From `c:\Users\tallu\Downloads\Kairo\ios-viny-p;ayer` in PowerShell or VS Code:

```powershell
git init
git add .
git commit -m "Vinyl: native iOS Apple Music player & WidgetKit extension"
git branch -M main
git remote add origin https://github.com/<your-username>/<your-repo>.git
git push -u origin main
```

---

## Step 2: Generate the Native Xcode Project (Borrowed Mac)

1. Install **XcodeGen** once on the Mac (requires Homebrew and Xcode 16+):
   ```bash
   brew install xcodegen
   ```
2. Clone your repo and generate `Vinyl.xcodeproj`:
   ```bash
   git clone https://github.com/<your-username>/<your-repo>.git
   cd <your-repo>
   xcodegen generate
   open Vinyl.xcodeproj
   ```
3. *(Recommended first sanity check)* Run unit tests on the iOS Simulator:
   - Select the **`Vinyl`** scheme and an iPhone Simulator (e.g. iPhone 16 Pro).
   - Press **`Cmd + U`** to verify `Vinyl`, `VinylWidget`, and `VinylTests` compile and pass all unit tests.

---

## Step 3: Stage A — Free Apple Personal Team Build (Initial Device Test)

Start here with your normal Apple Account (no \$99/yr membership required yet).

1. **Choose a globally unique Bundle ID prefix**:
   - In Xcode, open the **Vinyl** project → **Signing & Capabilities** for each target (`Vinyl`, `VinylWidget`, `VinylTests`).
   - Select your Apple Account (**Personal Team**) under **Team** with **Automatically manage signing** checked.
   - Change the Bundle Identifiers to something unique to you:
     - `Vinyl`: `com.<yourhandle>.vinyl.player`
     - `VinylWidget`: `com.<yourhandle>.vinyl.player.widget`
     - `VinylTests`: `com.<yourhandle>.vinyl.player.tests`
   *(Tip: You can also update these directly in `project.yml` and re-run `xcodegen generate`.)*

2. **Keep the default `Vinyl` scheme selected**:
   - The `Vinyl` scheme uses `Debug` configuration with `Vinyl-Personal.entitlements` (omitting App Groups so Free Personal Team signing succeeds cleanly).

3. **Prepare your iPhone 17 Pro**:
   - Connect your iPhone 17 Pro to the Mac via USB-C and tap **Trust This Computer**.
   - On iPhone: **Settings → Privacy & Security → Developer Mode** → toggle **ON** (requires reboot).

4. **Build & Install (`Cmd + R`)**:
   - Select your **iPhone 17 Pro** as the run destination and press **`Cmd + R`**.
   - On iPhone: **Settings → General → VPN & Device Management** → select your Apple Account → **Trust**.
   - Open **Vinyl**, tap the top-right **Device Diagnostics** icon (`waveform.badge.magnifyingglass`), and tap **Run MusicKit Probes** to verify what your Apple Account provisions.

> **Free Personal Team Reminders:**
> - Provisioned apps expire after **7 days** and must be re-run from Xcode to refresh.
> - Cross-process **App Groups** (`SharedNowPlayingStore` between `Vinyl` and `VinylWidget`) and **MusicKit** App ID services may require Stage B below if Xcode refuses to provision them on a Personal Team.

---

## Step 4: Stage B — Full Capabilities (MusicKit App Service + App Groups)

When enabling full MusicKit + live cross-process WidgetKit sync (or if you enroll in the **Apple Developer Program**):

1. In [developer.apple.com](https://developer.apple.com) → **Certificates, Identifiers & Profiles → Identifiers**:
   - Register an **App Group**: `group.com.<yourhandle>.vinyl.player`.
   - Register **App IDs** for `com.<yourhandle>.vinyl.player` and `com.<yourhandle>.vinyl.player.widget`.
   - On the main App ID (`com.<yourhandle>.vinyl.player`), enable **App Services → MusicKit** and **Capabilities → App Groups** (select `group.com.<yourhandle>.vinyl.player`).
   - On the widget App ID (`com.<yourhandle>.vinyl.player.widget`), enable **Capabilities → App Groups** (select `group.com.<yourhandle>.vinyl.player`).
2. Match the group identifier in three files (and push to GitHub):
   - `Shared/AppGroupConfig.swift` (`appGroupIdentifier`)
   - `Vinyl/Resources/Vinyl.entitlements`
   - `VinylWidget/Resources/VinylWidget.entitlements`
3. In Xcode on the Mac:
   - Switch the active scheme from `Vinyl` to **`Vinyl-FullCapabilities`** (`DebugFullCapabilities` configuration).
   - Press **`Cmd + R`** to deploy to your **iPhone 17 Pro**.

---

## Step 5: Add the Home Screen & Control Center Widgets

1. **Home Screen Widget**:
   - Long-press an empty area on your iPhone 17 Pro Home Screen → tap **Edit → Add Widget**.
   - Search for **Vinyl** and add the **Small**, **Medium**, or **Large** widget.
   - Dark & Light appearances automatically follow your iPhone system appearance.
2. **iOS 18 Control Center Control**:
   - Swipe down Control Center → tap **`+`** → **Add a Control** → search **Vinyl Play/Pause**.
3. **Verify End-to-End**:
   - Play a track in Toffee Player, lock the screen (verify Lock Screen artwork/metadata + controls + Live Activity), check the **Dynamic Island** (compact, minimal, expanded), return to Home Screen (verify widget artwork + Play/Pause/Next buttons), and tap the widget to jump straight into Now Playing (`vinyl://nowplaying`).

---

## Step 6: Configure the iPhone 17 Pro Action Button & Shortcuts

1. Open the iOS **Shortcuts** app and verify **Toffee Player** shortcuts appear (`Play or Pause`, `Play Next Track`, `Play Previous Track`, `Toggle Shuffle`, `Toggle Repeat`, `Open Toffee Player`, `Play Playlist`).
2. To bind an action to the physical **Action Button**:
   - Open **iOS Settings → Action Button**.
   - Swipe to **Shortcut** → tap **Choose a Shortcut** → select **Toffee Player** → pick your preferred action (e.g., *Play or Pause* or *Play Playlist*).
