# Huefold

Colour and icon your Mac folders. macOS 14 or later.

## Install

**Ready-made app:** download `Huefold.zip` from this repository's Releases page, unzip it and drag
`Huefold.app` to Applications. The app is not notarised, so macOS blocks the first launch. Open
System Settings → Privacy & Security and choose **Open Anyway**.

**From source:**

```bash
xcode-select --install          # once, if you do not have the tools
git clone <this repository URL> huefold
cd huefold
./install.sh
```

## Use

- Drop folders on the window. **Auto** previews a colour and icon from each name; **Colors** shuffles colours.
- Adjust in the **Color**, **Icon** and **Details** tabs, then press **Change icons**. Command-click selects several folders.
- **Reset** restores the default icon. The download button saves the icon as a PNG.
- Settings (gear button) → Folder Watcher styles new folders while Huefold is running.
- In Finder, right-click a folder → Services (or Quick Actions) → Huefold.

## Limits

- The interface is in English. Name matching covers English and some Hindi, Spanish, French and German words.
- Finder entries are Services, not a Finder Sync extension.
- Lucide icons are ISC licensed. SF Symbols are Apple's; check Apple's licence before distributing the app.
- Icons are stored per Mac and may be lost when folders are synced or copied to other file systems.

## Develop

```bash
swift test                 # needs full Xcode
./scripts/build_app.sh     # output in dist/
```
