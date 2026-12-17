<div align="center">

<img src="docs/icon.png" width="128" alt="CopyPaste icon">

# CopyPaste

**A tiny, native clipboard history for macOS. It lives in your menu bar.**

Everything you copy, one shortcut away.

[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#requirements)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-blue)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://swift.org)
[![Release](https://img.shields.io/github/v/release/emilkoto/CopyPaste-Tool)](https://github.com/emilkoto/CopyPaste-Tool/releases/latest)

</div>

---

## ✨ Features

- **📋 Menu bar history.** Click the icon to see your 15 most recent clips and paste any of them with one click.
- **⚡️ Global hotkey.** Press <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> anywhere to open a searchable picker next to your pointer. You can change the shortcut.
- **🖱️ Right-click paste.** <kbd>⌥ Option</kbd> + right-click anywhere opens the same picker instead of the context menu.
- **🔎 Instant search.** Type to filter. The search ignores case and accents.
- **🖼️ Text and images.** Each clip shows the app it came from and when you copied it.
- **📌 Pinned clips.** Pin the snippets you use all the time. They stay on top and are never trimmed.
- **🔒 Privacy.** Clips that password managers mark as concealed or transient are skipped. You can pause capture at any time. Everything stays on your Mac.
- **🪶 Lightweight.** Pure Swift with AppKit and SwiftUI. No dependencies, no Dock icon, no network.

## ⌨️ Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> | Open or close the history picker (configurable) |
| <kbd>⌥</kbd> + right-click | Open the picker at the pointer |
| <kbd>↑</kbd> <kbd>↓</kbd> | Move the selection |
| <kbd>↩</kbd> | Paste the selected clip |
| <kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd> | Paste clip 1–9 directly |
| <kbd>⌘</kbd><kbd>P</kbd> | Pin or unpin |
| <kbd>⌘</kbd><kbd>⌫</kbd> | Delete the clip |
| <kbd>Esc</kbd> | Close |

## 📦 Installation

1. Download `CopyPaste-1.0.0-arm64.zip` from the [latest release](https://github.com/emilkoto/CopyPaste-Tool/releases/latest).
2. Unzip it and move **CopyPaste.app** to `/Applications`.
3. Open it. The app is not notarized, so macOS may block the first launch. If it does, go to **System Settings → Privacy & Security** and click **Open Anyway**. You can also run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/CopyPaste.app
   ```
4. Grant **Accessibility** access when asked (see [Permissions](#-permissions)).

## 🔐 Permissions

CopyPaste asks for **Accessibility** access (System Settings → Privacy & Security → Accessibility). It needs it to:

- send <kbd>⌘</kbd><kbd>V</kbd> to the frontmost app, so the clip you pick is pasted for you;
- detect <kbd>⌥</kbd> + right-click.

Without it, the app still records your history. Picking a clip then only copies it, and you paste it yourself with <kbd>⌘</kbd><kbd>V</kbd>.

## 🛠️ Building from source

Requires Xcode (or the Command Line Tools) with Swift 6 on an Apple Silicon Mac.

```bash
git clone https://github.com/emilkoto/CopyPaste-Tool.git
cd CopyPaste-Tool
./build.sh install   # build, copy to /Applications and launch
```

| Command | Result |
| --- | --- |
| `./build.sh` | Builds `build/CopyPaste.app` |
| `./build.sh install` | Builds, installs to `/Applications` and launches |
| `./build.sh release` | Builds and creates `build/CopyPaste-<version>-arm64.zip` |

The script signs with your first *Apple Development* certificate, or with `$CODESIGN_ID` if you set it. A stable signature means macOS keeps the Accessibility permission across rebuilds. Without a certificate it falls back to ad-hoc signing.

## 🗂️ Project structure

```
Sources/
├── main.swift             App entry point (menu bar only, no Dock icon)
├── AppDelegate.swift      Status item and menu
├── ClipboardStore.swift   Pasteboard polling, history, persistence
├── HistoryPanel.swift     Floating search picker (SwiftUI)
├── HotKeyManager.swift    Global hotkey (Carbon)
├── RightClickTap.swift    ⌥ + right-click event tap
├── PasteService.swift     Paste simulation and Accessibility helpers
├── Preferences.swift      Settings window and hotkey recorder
└── Settings.swift         User defaults
Resources/                 Info.plist and app icon
tools/make_icon.swift      Generates the app icon
```

Your history is stored in `~/Library/Application Support/CopyPaste/`.

## Requirements

- macOS 14 Sonoma or later
- Apple Silicon (M1 or later)
