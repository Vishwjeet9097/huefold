import AppKit
import Combine
import HuefoldCore

struct HistoryEntry: Codable, Identifiable, Hashable {
    var path: String
    var style: FolderStyle
    var date: Date
    var id: String { path }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var folders: [URL] = []
    @Published var selection: Set<URL> = []
    @Published var draft = FolderStyle(color: Palette.swatches[6].rgb)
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
    private var pending: Set<String> = []

    private init() {
        watched = defaults.stringArray(forKey: "watched") ?? []
        paused = defaults.bool(forKey: "paused")
        nested = defaults.bool(forKey: "nested")
        if let data = try? Data(contentsOf: Self.historyFile),
           let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = saved
        }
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
        let neighbours = history.filter {
            $0.path != url.path && ($0.path as NSString).deletingLastPathComponent == parent
        }
        let color = SmartColor.pick(name: url.lastPathComponent, avoiding: neighbours.map(\.style.color.hue))
        let glyph = SmartIcon.symbol(for: url.lastPathComponent).map(Glyph.symbol) ?? .none
        return FolderStyle(color: color, glyph: glyph)
    }

    @discardableResult
    func apply(_ style: FolderStyle, to url: URL) -> Bool {
        let ok = NSWorkspace.shared.setIcon(Renderer.icon(for: style), forFile: url.path, options: [])
        if ok {
            history.removeAll { $0.path == url.path }
            history.insert(HistoryEntry(path: url.path, style: style, date: Date()), at: 0)
        }
        return ok
    }

    /// Styles many folders, yielding between each so the window stays responsive.
    func run(_ urls: [URL], style: @escaping (URL) -> FolderStyle) {
        Task {
            var done = 0
            for url in urls {
                if apply(style(url), to: url) { done += 1 }
                status = "Styled \(done) of \(urls.count)…"
                await Task.yield()
            }
            finish(done == urls.count
                ? "Styled \(done) folder(s)."
                : "Styled \(done) of \(urls.count). Check that you can write to the others.")
        }
    }

    func smart(_ urls: [URL]) {
        run(urls) { self.smartStyle(for: $0) }
    }

    func shuffle(_ urls: [URL]) {
        run(urls) { url in
            var style = self.smartStyle(for: url)
            style.color = Palette.swatches.randomElement()!.rgb
            return style
        }
    }

    func restore(_ urls: [URL]) {
        var done = 0
        for url in urls where NSWorkspace.shared.setIcon(nil, forFile: url.path, options: []) {
            history.removeAll { $0.path == url.path }
            done += 1
        }
        finish("Restored the default icon on \(done) folder(s).")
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
        guard !pending.contains(path) else { return }
        pending.insert(path)
        Task {
            // Give the user time to finish naming the folder.
            try? await Task.sleep(for: .seconds(4))
            pending.remove(path)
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
