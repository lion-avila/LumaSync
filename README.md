<div align="center">
  <br />
  <picture>
    <source media="(prefers-color-scheme: light)" srcset="Assets/lumasync-logo.svg" />
    <source media="(prefers-color-scheme: dark)" srcset="Assets/lumasync-logo-white.svg" />
    <img src="Assets/lumasync-logo-white.svg" alt="LumaSync Logo" width="84" height="84" />
  </picture>

  <h1>LumaSync</h1>

  <p>
    <strong>A fast, native macOS menu-bar controller for Robobloq monitor backlights.</strong><br />
    True white-balance calibration, 60 FPS ambient screen sync, zero-driver CoreAudio music visualization, and full macOS automation — built in pure Swift &amp; SwiftUI.
  </p>

  <p>
    <img src="https://img.shields.io/badge/macOS-14.2%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.2+" />
    <img src="https://img.shields.io/badge/Apple%20Silicon-Native-111111?style=flat-square" alt="Apple Silicon Native" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+" />
    <img src="https://img.shields.io/badge/License-MIT-2ea44f?style=flat-square" alt="MIT License" />
  </p>

  <p>
    <a href="#preview">Preview</a> •
    <a href="#features">Features</a> •
    <a href="#installation">Installation</a> •
    <a href="#shortcuts--automation">Automation</a> •
    <a href="#hardware--permissions">Hardware</a>
  </p>
</div>

---

## Why LumaSync?

Robobloq's official Electron **SyncLight** app hasn't been updated in years, stays permanently stuck in the macOS Dock, leaks `.tmp` config files, and drives RGB LEDs equally (`1:1:1`) — making "white" look strongly blue.

**LumaSync** replaces it from the ground up as a lightweight native macOS utility inspired by modern macOS menu-bar design:

- **Zero Dock Clutter** — Lives quietly in your menu bar (`LSUIElement = true`) and only appears in the Dock while the Settings window is open.
- **Colors That Match Your Eyes** — Per-channel RGB white-balance + perceptual gamma calibration applied uniformly across solid colors, screen sync, music visualizer, and effects.
- **Native Apple Silicon Performance** — Direct `IOKit` HID (`~0.8 ms` latency), GPU-downscaled `ScreenCaptureKit`, hardware-accelerated `vDSP` FFT audio, and smoked Liquid Glass UI.

---

## Preview

### Menu Bar Popover

<table>
  <tr>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/color-white.png" alt="Color & White" width="320" /><br />
      <sub><strong>Color &amp; True White</strong> — Kelvin presets, 2D spectrum, favorites &amp; saved scenes</sub>
    </td>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/ambient-screen-sync.png" alt="Ambient Screen Sync" width="320" /><br />
      <sub><strong>Ambient Screen Sync</strong> — 60 FPS ScreenCaptureKit, Auto Crop &amp; anti-shimmer blur</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/music-visualizer.png" alt="Music Visualizer" width="320" /><br />
      <sub><strong>Music Visualizer</strong> — 12 CoreAudio FFT modes with zero virtual drivers</sub>
    </td>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/calibrated-scenes.png" alt="Calibrated Scenes" width="320" /><br />
      <sub><strong>Calibrated Scenes</strong> — 10 smooth 30 FPS ambient animations</sub>
    </td>
  </tr>
</table>

### LumaSync Settings

<table>
  <tr>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/settings-general.png" alt="General Settings" /><br />
      <sub><strong>General</strong> — Launch at login, default startup mode, Appearance &amp; Liquid Glass</sub>
    </td>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/settings-calibration.png" alt="Color Calibration" /><br />
      <sub><strong>Calibration</strong> — Live Test White mode, RGB gain, Gamma &amp; USB power cap</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/settings-automation.png" alt="Automation Settings" /><br />
      <sub><strong>Automation</strong> — Circadian Day→Night warmth &amp; App-Aware Auto Profiles</sub>
    </td>
    <td align="center" width="50%">
      <img src="Assets/Screenshots/settings-shortcuts.png" alt="Keyboard Shortcuts & URL Scheme" /><br />
      <sub><strong>Shortcuts &amp; URLs</strong> — Global hotkeys &amp; 1-click Apple Shortcuts / Focus Mode links</sub>
    </td>
  </tr>
</table>

---

## Features

- **True White-Balance Calibration:** Fix blue-tinted RGB LEDs once with live **Test White**, per-channel R/G/B gain, perceptual gamma, wire-order mapping (`RGB`, `GRB`, etc.), and proportional USB power capping (`R + G + B ≤ 255`).
- **60 FPS Ambient Screen Sync:** GPU-downscaled `ScreenCaptureKit` capture with **Auto Crop** (ignores cinema black bars), multi-pass spatial edge blur, dark-scene anti-shimmer hysteresis, and a dedicated **Sync Brightness Boost** (`1.0x – 2.5x`).
- **CoreAudio Music Visualizer (12 Profiles):** Captures live Mac system audio directly via Apple's **CoreAudio Process Tap** — no BlackHole or virtual audio drivers, and **no purple screen-sharing indicator** in your menu bar. Automatically fades off when music pauses, with Left/Right-only **Stereo VU**, **Fire EQ**, **Dual Comet**, **Vinyl Lo-Fi**, **Beat Strobe**, **Aurora Flow**, **Prism Spark**, and more.
- **10 Calibrated Ambient Scenes:** *Aurora, Rainbow Flow, Sunset Drift, Fireplace, Deep Ocean, Cyberpunk, Breathing, Warm Candle, Prism Wave,* and *Night Focus* running smoothly at 30 FPS.
- **1-Click Saved Scenes:** Save any setup with a custom name and SF Symbol icon, trigger it from the popover or menu-bar right-click menu, and optionally restore your last-used scene automatically on launch.
- **Smart Background Behavior:** Native **Launch at Login** (`SMAppService`), automatic **sleep/wake off & restore**, smooth power fade transitions, and automatic handoff if legacy SyncLight is holding the USB port.

---

## Installation

### Requirements
- **macOS 14.2+** (Apple Silicon recommended)
- **Xcode Command Line Tools** (Swift 5.9+)

### Build & Install

```bash
git clone https://github.com/lion-avila/LumaSync.git
cd LumaSync
chmod +x build_app.sh
./build_app.sh
```

`build_app.sh` compiles the release binary, renders `AppIcon.icns` from the vector logo, signs the bundle with a stable identifier requirement (`com.lumasync.app`), and installs directly to `/Applications/LumaSync.app`.

Launch it:

```bash
open /Applications/LumaSync.app
```

Run unit tests:

```bash
swift test
```

---

## Shortcuts & Automation

### Global Keyboard Shortcuts
Works inside any app or full-screen game/movie with **no Accessibility permissions** (powered by Carbon `RegisterEventHotKey`). Fully customizable in **Settings → Keyboard Shortcuts**:

| Action | Default Shortcut |
| :--- | :---: |
| Toggle Power | `⌃⌥⌘L` |
| Toggle Screen Sync | `⌃⌥⌘S` |
| Toggle Music Visualizer | `⌃⌥⌘M` |
| Brightness Up | `⌃⌥⌘↑` |
| Brightness Down | `⌃⌥⌘↓` |

### `lumasync://` URL Scheme (Apple Shortcuts, Focus Modes & Raycast)

Trigger LumaSync from macOS Focus Modes, Apple Shortcuts, Raycast, or Terminal (`open "lumasync://..."`):

| Action | URL |
| :--- | :--- |
| Power On / Off / Toggle | `lumasync://on` · `lumasync://off` · `lumasync://toggle` |
| Switch Mode | `lumasync://mode/color` · `sync` · `audio` · `effects` |
| Set Color Temperature | `lumasync://kelvin/2700` *(1800–8000)* |
| Set Hex Color | `lumasync://color/FF8C3B` |
| Set Brightness | `lumasync://brightness/80` *(5–100)* |
| Apply Saved Scene | `lumasync://scene/Work%20White` |
| Start Ambient Effect | `lumasync://effect/Aurora` |

---

## Hardware & Permissions

- **Supported Hardware:** Robobloq SyncLight / QuikLight USB HID LED controllers (`VendorID: 0x1A86`, `ProductID: 0xFE07`, Vendor UsagePage `0xFF00`). Supports 3-edge and 4-edge monitor strips; auto-detects LED count from firmware.
- **Permissions (On-Demand Only):**
  - **Screen Recording** — Only requested when using **Ambient Screen Sync**.
  - **System Audio Recording** — Only requested when using **Music Visualizer (System Audio)**.
  - **Microphone** — Only requested if switching Music Visualizer to **Microphone** mode.
- **Wall Calibration Tip:** The default **Balanced Fix** profile (`R: 1.00, G: 0.50, B: 0.33, Gamma: 1.90`) is calibrated for a Robobloq RGB strip against a gray wall. For a pure white or colored wall, open **Settings → Calibration → Test White** to tune live.

<details>
<summary><strong>Project Structure</strong></summary>

```text
LumaSync/
├── Assets/
│   ├── lumasync-logo.svg
│   ├── lumasync-logo-white.svg
│   └── Screenshots/
├── Resources/Info.plist
├── Sources/LumaSync/
│   ├── App/           # AppState, persistence, URL handler, main entry
│   ├── Audio/         # CoreAudio Process Tap + vDSP FFT Music Visualizer
│   ├── Automation/    # GlobalHotKeyManager, AppProfileMonitor, CircadianController
│   ├── Calibration/   # RGBColor, Kelvin, Gamma, White-Balance & USB power cap
│   ├── Effects/       # 30 FPS calibrated software ambient scenes
│   ├── Hardware/      # Robobloq USB HID protocol & IOKit controller
│   ├── Sync/          # 60 FPS ScreenCaptureKit edge sampler & anti-shimmer pipeline
│   └── UI/            # Smoked Liquid Glass popover & Vorssaint-style Settings window
├── Tests/LumaSyncTests/
├── Package.swift
└── build_app.sh
```

</details>

---

## License

MIT — see [LICENSE](LICENSE).
