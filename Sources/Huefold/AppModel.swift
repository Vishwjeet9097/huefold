import AppKit
import Combine
import HuefoldCore

struct HistoryEntry: Codable, Identifiable, Hashable {
    var path: String
    var style: FolderStyle
    var date: Date
    var id: String { path }
}

enum Page { case home, history, settings }

/// What the last change did, shown on the confirmation screen.
struct ApplyResult: Equatable {
    var done: [URL]
    var failed: [URL]
    var restored = false
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var folders: [URL] = []
    @Published var selection: Set<URL> = []
    @Published var draft = FolderStyle(color: Palette.swatches[6].rgb)
    /// Styles chosen but not yet written to the folder.
    @Published var pending: [URL: FolderStyle] = [:]
    @Published var page = Page.home
    @Published var result: ApplyResult?
    @Published private(set) var busy = false
    @Published var tab = "Color"
    @Published private(set) var recents: [RGB] = []
    @Published private(set) var history: [HistoryEntry] = []
    @Published var status = "Drop folders here to begin."
    @Published private(set) var watched: [String]
    @Published var paused: Bool { didSet { defaults.set(paused, forKey: "paused"); restartWatcher() } }
    @Published var nested: Bool { didSet { defaults.set(nested, forKey: "nested") } }
    /// Bumped after icons change so thumbnails redraw.
    @Published private(set) var revision = 0

    var openMainWindow: (() -> Void)?

    private let defaults = UserDefaults.standard
    private var watcher: Watcher?
    private var queued: Set<String> = []

    private init() {
        watched = defaults.stringArray(forKey: "watched") ?? []
        paused = defaults.bool(forKey: "paused")
        nested = defaults.bool(forKey: "nested")
        if let data = try? Data(contentsOf: Self.historyFile),
           let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = saved
        }
        recents = (defaults.stringArray(forKey: "recents") ?? []).compactMap(RGB.init(hexString:))
        watcher = Watcher { [weak self] url in
            // The watcher delivers on the main queue.
            MainActor.assumeIsolated { self?.noticed(url) }
        }
        restartWatcher()
    }

    // MARK: Folder list

    func add(_ urls: [URL]) {
        var added: [URL] = []
        for url in urls.map(\.standardizedFileURL) where Self.isPlainFolder(url) {
            if !folders.contains(url) { folders.append(url) }
            added.append(url)
        }
        if !added.isEmpty {
            selection = Set(added)
            status = "\(folders.count) folder(s) in the list."
        }
    }

    func addSubfolders(of parent: URL) {
        let children = (try? FileManager.default.contentsOfDirectory(
            at: parent, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        add(children.filter { WatchRules.shouldStyle(name: $0.lastPathComponent) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending })
    }

    func removeSelected() {
        folders.removeAll { selection.contains($0) }
        selection = []
    }

    var targets: [URL] { folders.filter { selection.contains($0) } }

    static func isPlainFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }

    // MARK: Styling

    func smartStyle(for url: URL) -> FolderStyle {
        let parent = url.deletingLastPathComponent().path
        func isNeighbour(_ path: String) -> Bool {
            path != url.path && (path as NSString).deletingLastPathComponent == parent
        }
        let hues = history.filter { isNeighbour($0.path) }.map(\.style.color.hue)
            + pending.filter { isNeighbour($0.key.path) }.map(\.value.color.hue)
        let color = SmartColor.pick(name: url.lastPathComponent, avoiding: hues)
        let glyph = Library.lucide.suggestion(for: url.lastPathComponent).map(Glyph.lucide) ?? .none
        return FolderStyle(color: color, glyph: glyph)
    }

    /// What the folder will look like after "Change icons".
    func style(for url: URL) -> FolderStyle {
        pending[url] ?? history.first { $0.path == url.path }?.style ?? draft
    }

    /// Changes one property everywhere without overwriting the others.
    func edit(_ change: (inout FolderStyle) -> Void) {
        for url in targets {
            var style = style(for: url)
            change(&style)
            pending[url] = style
        }
        change(&draft)
    }

    func select(_ url: URL, extending: Bool) {
        if extending {
            if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
        } else {
            selection = [url]
            draft = style(for: url)
        }
    }

    func remove(_ url: URL) {
        folders.removeAll { $0 == url }
        selection.remove(url)
        pending[url] = nil
    }

    func clear() {
        folders = []
        selection = []
        pending = [:]
        status = "Drop folders here to begin."
    }

    /// Previews Smart style without writing anything.
    func auto() {
        for url in targets { pending[url] = smartStyle(for: url) }
        if let first = targets.first, let style = pending[first] { draft = style }
    }

    func shuffleColors() {
        var colors = Palette.swatches.map(\.rgb).shuffled()
        for url in targets {
            if colors.isEmpty { colors = Palette.swatches.map(\.rgb).shuffled() }
            var style = style(for: url)
            style.color = colors.removeLast()
            pending[url] = style
        }
    }

    func change() {
        let styles = Dictionary(uniqueKeysWithValues: targets.map { ($0, style(for: $0)) })
        run(targets) { styles[$0]! }
    }

    @discardableResult
    func apply(_ style: FolderStyle, to url: URL) -> Bool {
        let ok = NSWorkspace.shared.setIcon(Renderer.icon(for: style), forFile: url.path, options: [])
        if ok {
            history.removeAll { $0.path == url.path }
            history.insert(HistoryEntry(path: url.path, style: style, date: Date()), at: 0)
            pending[url] = nil
            // Ask Finder to redraw the folder.
            NSWorkspace.shared.noteFileSystemChanged(url.path)
            recents.removeAll { $0 == style.color }
            recents.insert(style.color, at: 0)
            recents = Array(recents.prefix(9))
            defaults.set(recents.map(\.hexString), forKey: "recents")
        }
        return ok
    }

    /// Styles many folders, yielding between each so the window stays responsive.
    func run(_ urls: [URL], style: @escaping (URL) -> FolderStyle) {
        guard !busy, !urls.isEmpty else { return }
        busy = true
        result = nil
        Task {
            var done: [URL] = []
            var failed: [URL] = []
            for url in urls {
                status = "Applying \(done.count + failed.count + 1) of \(urls.count)…"
                await Task.yield()
                if apply(style(url), to: url) { done.append(url) } else { failed.append(url) }
            }
            busy = false
            finish(failed.isEmpty
                ? "Styled \(done.count) folder(s)."
                : "Styled \(done.count) of \(urls.count). Check that you can write to the others.")
            result = ApplyResult(done: done, failed: failed)
        }
    }

    func smart(_ urls: [URL]) {
        run(urls) { self.smartStyle(for: $0) }
    }

    func restore(_ urls: [URL]) {
        guard !busy, !urls.isEmpty else { return }
        var done: [URL] = []
        var failed: [URL] = []
        for url in urls {
            if NSWorkspace.shared.setIcon(nil, forFile: url.path, options: []) {
                history.removeAll { $0.path == url.path }
                pending[url] = nil
                NSWorkspace.shared.noteFileSystemChanged(url.path)
                done.append(url)
            } else {
                failed.append(url)
            }
        }
        finish("Restored the default icon on \(done.count) folder(s).")
        result = ApplyResult(done: done, failed: failed, restored: true)
    }

    private func finish(_ message: String) {
        status = message
        revision += 1
        save()
    }

    // MARK: Watching

    func watch(_ url: URL) {
        let path = url.standardizedFileURL.path
        guard !watched.contains(path) else { return }
        watched.append(path)
        defaults.set(watched, forKey: "watched")
        restartWatcher()
    }

    func unwatch(_ path: String) {
        watched.removeAll { $0 == path }
        defaults.set(watched, forKey: "watched")
        restartWatcher()
    }

    private func restartWatcher() {
        if paused { watcher?.stop() } else { watcher?.start(paths: watched) }
    }

    private func noticed(_ url: URL) {
        let path = url.standardizedFileURL.path
        guard !queued.contains(path) else { return }
        queued.insert(path)
        Task {
            // Give the user time to finish naming the folder.
            try? await Task.sleep(for: .seconds(4))
            queued.remove(path)
            styleIfNew(URL(fileURLWithPath: path, isDirectory: true))
        }
    }

    private func styleIfNew(_ url: URL) {
        guard !paused, Self.isPlainFolder(url),
              let root = watched.first(where: { url.path.hasPrefix($0 + "/") })
        else { return }
        let relative = url.path.dropFirst(root.count + 1).split(separator: "/").map(String.init)
        guard nested || relative.count == 1,
              relative.allSatisfy({ WatchRules.shouldStyle(name: $0) }),
              // Never replace an icon that is already there.
              !FileManager.default.fileExists(atPath: url.appendingPathComponent("Icon\r").path)
        else { return }
        if apply(smartStyle(for: url), to: url) {
            finish("Styled new folder “\(url.lastPathComponent)”.")
        }
    }

    // MARK: Persistence

    private static var historyFile: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Huefold", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("history.json")
    }

    private func save() {
        if history.count > 2000 { history.removeLast(history.count - 2000) }
        if let data = try? JSONEncoder().encode(history) {
            try? data.write(to: Self.historyFile, options: .atomic)
        }
    }
}
