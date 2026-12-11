# Toffee Mascot — Rive Rigging, Animation & Export Workflow

This folder organizes all vector source artwork, Rive project files, and runtime exports for **Toffee**, the Shih Tzu mascot of **Toffee Player**.

---

## 1. Environment Check (Verified)
- **Rive CLI (`rive`) / Rive Desktop**: Not currently installed on this Windows machine (and no Rive MCP server is connected).
- **Automated Here**:
  - `RiveAssets/ToffeeCharacter/Parts/` — **14 studio-illustrated, true-transparent PNG character parts** (`01_head.png` through `14_microphone.png`) sliced cleanly from `toffee_parts_sheet.png` (matching your exact Toffee mascot!).
  - `RiveAssets/ToffeeCharacter/toffee_rig.svg` — Optional minimal vector starter if you prefer pure vector shapes.
  - `RiveAssets/Exports/Widgets/ToffeeWidget_Transparent.png` — Transparent-background static asset for WidgetKit.
  - `RiveAssets/Exports/DynamicIsland/ToffeeDynamicIsland_Badge.png` — Compact transparent badge for Dynamic Island.
  - SwiftUI runtime integration (`RiveRuntime` SPM package in `project.yml`, `ToffeeRiveMascotView.swift`, and `ToffeeMascotStateMapper.swift`).
- **Requires Your Rive Editor / Rive CLI Session**:
  - Rigging bones & meshes, animating the 7 timelines, wiring `ToffeeStateMachine`, and exporting `toffee_mascot.riv`.
  - *(We never fabricate or stub a fake `.riv` binary.)*

---

## 2. Folder Structure

```text
RiveAssets/
├── README_RIVE_WORKFLOW.md
├── ToffeeCharacter/
│   └── toffee_rig.svg                  # Editable multi-layer vector rig
├── RiveProject/                        # Save your editable Rive project (.rev / RML) here
└── Exports/
    ├── Rive/                           # Copy exported toffee_mascot.riv here
    ├── Widgets/
    │   └── ToffeeWidget_Transparent.png
    └── DynamicIsland/
        └── ToffeeDynamicIsland_Badge.png

Vinyl/Resources/Rive/                   # App bundle location for toffee_mascot.riv
```

---

## 3. Importing the Smooth Illustrated Character Parts into Rive (`https://rive.app` or Rive Desktop)

Using the **14 transparent PNG parts** in `RiveAssets/ToffeeCharacter/Parts/` preserves the exact soft fluffy shading of Toffee (far smoother than raw geometric SVGs) and lets you bend ears, tail, and torso organically with Rive **Meshes + Bones**:

1. Open [rive.app](https://rive.app) (or Rive Desktop) and create a **New File**.
2. Set the Artboard size to **`500 × 500 px`**, **Transparent background**, and rename the Artboard to **`Toffee`**.
3. Open **Windows File Explorer** to `RiveAssets\ToffeeCharacter\Parts\`, select all **14 `.png` files**, and drag them into Rive's **Assets** panel (or click **Assets → `+`** to upload them).
4. Drag the parts onto your `Toffee` Artboard in back-to-front layer order:
   - `09_tail.png` (behind body)
   - `07_back_paw_left.png`, `08_back_paw_right.png`
   - `04_body.png`
   - `05_front_paw_left.png`, `06_front_paw_right.png`
   - `02_ear_left.png`, `03_ear_right.png`
   - `01_head.png`
   - `10_expression_open.png`, `11_expression_sleepy.png`, `12_expression_happy_singing.png` (aligned over the face; toggle opacity per animation)
   - `13_headphones.png` (aligned over the head/ears)
   - `14_microphone.png` (aligned by `06_front_paw_right.png` for the Singing state)

---

## 4. Bone Skeleton & Mesh Weighting

In Rive's **Setup** mode (`B` for Bone tool):

1. **Create Hierarchy**:
   - `Bone_Root` (Pelvis center `x:200, y:290`)
     - `Bone_Spine` (upward to `x:200, y:235`)
       - `Bone_Head` (neck pivot `x:200, y:224` → top of head `x:200, y:125`)
         - `Bone_Ear_L` (`x:122, y:132` → `x:98, y:215`)
         - `Bone_Ear_R` (`x:278, y:132` → `x:302, y:215`)
         - `Bone_TopKnot` (`x:200, y:96` → `x:200, y:62`)
       - `Bone_Arm_L` (`x:168, y:272` → `x:168, y:328`)
       - `Bone_Arm_R` (`x:232, y:272` → `x:232, y:328`)
     - `Bone_Tail` (`x:262, y:286` → `x:310, y:224`)
2. **Bind Groups & Meshes**:
   - Parent `Head` (excluding `Ear_L` / `Ear_R`) to `Bone_Head`.
   - Parent `Headphones` to `Bone_Head` so headphones follow every head tilt automatically.
   - Parent `FrontPaw_L` to `Bone_Arm_L`; `FrontPaw_R` and `Microphone` to `Bone_Arm_R`.
   - Convert `Ear_L`, `Ear_R`, and `Tail` paths into **Meshes** (4–6 edge vertices + 2 internal vertices), bind `Ear_L` → `Bone_Ear_L`, `Ear_R` → `Bone_Ear_R`, and `Tail` → `Bone_Tail`, and auto-weight + smooth weights so ears and tail bend organically.

---

## 5. Required 7 Timelines (Animate Mode)

Create these exact animation names (looping where noted, ~60 fps):

1. **`Idle`** *(Loop, 3.0s)*:
   - `Body` subtle Y-scale breathing (`1.00 → 1.025 → 1.00`).
   - Quick natural blink at `2.2s` (`EyeBall_L/R` opacity `100% → 0% → 100%`, `EyeSleepyLid_L/R` opacity `0% → 100% → 0%` over 6 frames).
   - `Headphones` opacity `0%`, `Microphone` opacity `0%`.
2. **`Listening`** *(Loop, 1.6s)*:
   - `Headphones` opacity `100%`, `Microphone` opacity `0%`.
   - `Bone_Head` gentle side-to-side nod (`-4° ↔ +4°`), `Bone_Ear_L/R` subtle secondary lag (`±6°`).
   - `FrontPaw_L` gentle tap on beat.
3. **`Singing`** *(Loop, 1.8s)*:
   - `Microphone` opacity `100%`, `Headphones` opacity `0%`.
   - `Bone_Arm_R` lifts paw + mic toward mouth (`-14°`).
   - `Mouth_Neutral` opacity `0%`; alternate `Mouth_Singing_Open` & `Mouth_Smile` smoothly; `Bone_Head` expressive tilt.
4. **`Dancing`** *(Loop, 1.2s)*:
   - Energetic bounce on `Bone_Root` Y (`0 → -8 → 0`), alternating `Bone_Arm_L/R` groove (`±16°`), rapid happy `Bone_Tail` wag (`-18° ↔ +22°`), `Mouth_Smile` opacity `100%`.
5. **`Sleeping`** *(Loop, 4.0s)*:
   - `Bone_Head` lowered (`y +12`, tilt `-8°`), `EyeSleepyLid_L/R` opacity `100%`, `EyeBall_L/R` opacity `0%`.
   - Slow deep torso breath (`1.00 → 1.04 → 1.00`).
6. **`Happy`** *(One-Shot or Loop, 1.2s)*:
   - Ear perk (`Bone_Ear_L/R` outward `+12°`), `Mouth_Smile` `100%`, joyful hop, brisk tail wag.
7. **`Paused`** *(Loop, 3.2s)*:
   - Calm resting posture, `Headphones` opacity `100%` (optional), slow chest rise, soft half-blink.

---

## 6. State Machine (`ToffeeStateMachine`) & Inputs

Create a State Machine named **`ToffeeStateMachine`** with these exact **7 Inputs** (case-sensitive—must match `ToffeeRiveMascotView.swift`):

| Input Name | Type | Purpose |
| :--- | :--- | :--- |
| `isPlaying` | `Boolean` | `true` when music is actively playing |
| `isPaused` | `Boolean` | `true` when playback is paused |
| `isSinging` | `Boolean` | `true` when Singing mode is active |
| `isDancing` | `Boolean` | `true` when high-energy Dancing mode is active |
| `isSleeping` | `Boolean` | `true` for Sleeping / quiet idle |
| `mood` | `Number` | `0` = Calm, `1` = Happy, `2` = Cozy/Sleepy |
| `energy` | `Number` | `0.0 ... 1.0` intensity / tempo scale |

### Recommended Transitions (with `180–250ms` smooth mix duration)
- `Entry` → `Idle`
- `Idle` ↔ `Sleeping` (`isSleeping == true` / `false`)
- `Any State` → `Singing` (`isPlaying == true && isSinging == true`)
- `Any State` → `Dancing` (`isPlaying == true && isDancing == true && energy >= 0.7`)
- `Any State` → `Listening` (`isPlaying == true && !isSinging && !isDancing`)
- `Listening` / `Singing` / `Dancing` → `Paused` (`isPaused == true`)
- `Any State` → `Happy` (`mood == 1 && !isSleeping`)

---

## 7. Exporting `.riv` into Toffee Player

1. In Rive Editor: **Export → Download → Rive (.riv)** (Runtime format).
2. Save the file as **`toffee_mascot.riv`** in **both**:
   - `RiveAssets/Exports/Rive/toffee_mascot.riv`
   - `Vinyl/Resources/Rive/toffee_mascot.riv`
3. Re-run `xcodegen generate` on your Mac if needed and build in Xcode (`Cmd + R`). `ToffeeRiveMascotView` automatically detects `toffee_mascot.riv` in the app bundle and drives `ToffeeStateMachine` directly from live `PlaybackStateSnapshot` updates!
