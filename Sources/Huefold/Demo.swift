import AppKit
import HuefoldCore

/// `--demo <folder> <tab>` fills the window with sample folders, for screenshots and checks.
@MainActor
enum Demo {
    static func runIfRequested() {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--demo"), arguments.count > flag + 2 else { return }
        let root = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
        let model = AppModel.shared
        let folders = ["Photos", "Invoices", "Music", "MEV-AWS Cred", "Projects", "Travel"].map {
            root.appendingPathComponent($0, isDirectory: true)
        }
        for url in folders { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
        model.add(folders)
        model.auto()
        for url in folders { model.apply(model.style(for: url), to: url) }
        model.select(folders[3], extending: false)
        model.tab = arguments[flag + 2]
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
