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

- Drop folders on the window, pick a colour and icon, then **Apply to selected**.
- **Smart style** chooses both from the folder name.
- **Add subfolders…** styles everything inside a folder.
- Settings → Folder Watcher styles new folders while Huefold is running.
- In Finder, right-click a folder → Services (or Quick Actions) → Huefold. If the entries are missing,
  enable them in System Settings → Keyboard → Keyboard Shortcuts → Services.
- Folder Watcher may need Full Disk Access for protected locations.

## Limits in 1.0

- The interface is in English. Name matching covers English and some Hindi, Spanish, French and German words.
- Finder entries are Services, not a Finder Sync extension.
- Symbols are Apple's SF Symbols. Check Apple's licence terms before distributing the app to others.
- Icons are stored per Mac and may be lost when folders are synced or copied to other file systems.

## Develop

```bash
swift test                 # needs full Xcode
./scripts/build_app.sh     # output in dist/
```
