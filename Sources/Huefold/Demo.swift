import AppKit
import HuefoldCore

/// HUEFOLD_DEMO=<folder> HUEFOLD_TAB=<tab> fills the window with sample folders, for screenshots and checks.
@MainActor
enum Demo {
    static func runIfRequested() {
        // Environment variables, because AppKit treats path arguments as documents to open.
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["HUEFOLD_DEMO"], let tab = environment["HUEFOLD_TAB"] else { return }
        let root = URL(fileURLWithPath: path, isDirectory: true)
        let model = AppModel.shared
        let folders = ["Photos", "Invoices", "Music", "MEV-AWS Cred", "Projects", "Travel"].map {
            root.appendingPathComponent($0, isDirectory: true)
        }
        for url in folders { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
        model.add(folders)
        model.auto()
        for url in folders { model.apply(model.style(for: url), to: url) }
        model.select(folders[3], extending: false)
        if tab == "History" { model.page = .history }
        else if tab == "Settings" { model.page = .settings }
        else if tab == "Applied" { model.change() }
        else { model.tab = tab }
        model.status = "6 folders in the list."

        // Save what Finder will actually read back, to check sharpness.
        let icon = NSWorkspace.shared.icon(forFile: folders[3].path)
        print("representations:", icon.representations.map { "\(Int($0.size.width))pt/\($0.pixelsWide)px" })
        for pixels in [32, 256, 1024] {
            var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
            if let image = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil),
               let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
                try? data.write(to: root.appendingPathComponent("icon-\(pixels).png"))
            }
        }
        fflush(stdout)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first { $0.canBecomeMain }?.setFrame(NSRect(x: 20, y: 20, width: 1000, height: 700), display: true)
        }
    }
}
