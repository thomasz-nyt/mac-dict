# MacDict

A keyboard-first English–Chinese dictionary for macOS, for people learning English. It reads Apple's installed dictionaries and works offline: nothing you look up leaves your Mac.

## Status

Functional MVP for macOS 14+ on Apple Silicon. Distributed as source while no Apple Developer ID is available.

## Features

- Tap a word with three fingers to see it in a popup. Turn off **Look up & data detectors** in Trackpad settings.
- Look up selected text from another app with Control–Option–D.
- Type an English or Chinese word with Control–Option–Space.
- English definitions from New Oxford American Dictionary.
- Chinese translations, pinyin and bilingual examples from Oxford Chinese Dictionary.
- Hear an English word with Command–1.
- Local favorites and history. A screen to review them is not built yet.

## Set up the dictionaries

1. Open **Dictionary** → **Settings**.
2. Enable **New Oxford American Dictionary** and **Oxford Chinese Dictionary (Simplified Chinese - English)**.
3. Wait for both to download.

For natural pronunciation, download a Premium English voice in **System Settings → Accessibility → Spoken Content**, then choose it in MacDict's settings.

## Build

Requires an Apple Silicon Mac, macOS 14+, and Xcode 15.3+ or matching Command Line Tools.

```bash
Scripts/build-app.sh
open dist/MacDict.app
```

The packaging script gives the app a stable bundle identifier, which Accessibility permission needs.

## Accessibility permission

Typed search needs no permission. Looking up selected text does:

1. Launch MacDict.
2. Choose **Grant Accessibility Access…** from the menu-bar menu.
3. Enable MacDict in **System Settings → Privacy & Security → Accessibility**.

Some apps, Alma among them, do not report where their words are. There, a tap on plain text double-clicks the word, copies it and restores your clipboard. Clipboard history apps may record the copied word. It is not done over buttons or links, or while the clipboard holds something marked private. Other apps are only read, never clicked.

Herdr exposes no text at all. There, select a word, then tap: MacDict copies your selection without clicking.

To keep the permission across rebuilds, create a local signing certificate once:

```bash
Scripts/create-signing-certificate.sh
```

It adds "MacDict Local Signing" to your login keychain. Without it, builds are signed anonymously and macOS asks again after each change.

## Verification

```bash
swift test
Scripts/build-app.sh
```

Tests that read the installed dictionaries are skipped where they are unavailable. CI cannot check voices, permissions or selection in other apps; check those on a real Mac.

## Known limits

- Apple's dictionary access calls used here are undocumented and may break in a macOS update. See [the decision record](docs/adr/0001-private-dictionary-services.md).
- Synthesized pronunciation of words such as "read" and "lead" may not match the sense you want.
- In apps that do not report word positions, text in a clickable list row would be double-clicked.
- A trackpad connected after MacDict starts is noticed only after sleep or a restart of MacDict.
- Anything running as you can sign with the local certificate, and so imitate MacDict's Accessibility permission. Delete the certificate if that matters more than keeping the permission.
- Three-finger tap cannot read words in images or scanned pages.
- Global shortcuts are fixed.
- Builds are not notarized. Build from source rather than bypass Gatekeeper.
