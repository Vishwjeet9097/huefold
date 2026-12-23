import AppKit
import SwiftUI

/// Handles the entries declared under NSServices in Info.plist.
@MainActor
final class ServiceProvider: NSObject {
    private func folders(_ pasteboard: NSPasteboard) -> [URL] {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
        return urls.map(\.standardizedFileURL).filter(AppModel.isPlainFolder)
    }

    @objc func smartStyle(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        AppModel.shared.smart(folders(pasteboard))
    }

    @objc func restoreIcon(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        AppModel.shared.restore(folders(pasteboard))
    }

    @objc func customise(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        AppModel.shared.page = .home
        AppModel.shared.add(folders(pasteboard))
        AppModel.shared.openMainWindow?()
        NSApp.activate(ignoringOtherApps: true)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let services = ServiceProvider()

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = AppModel.shared
        NSApp.servicesProvider = services
        NSUpdateDynamicServices()
        Demo.runIfRequested()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        AppModel.shared.add(urls)
    }

    // Stay in the menu bar so the watcher keeps running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct MenuContent: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Huefold") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Toggle("Pause folder watching", isOn: $model.paused)
        Button("Settings…") {
            model.page = .settings
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button("Quit Huefold") { NSApp.terminate(nil) }
    }
}

@main
struct HuefoldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        Window("Huefold", id: "main") {
            ContentView().environmentObject(model)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1100, height: 720)
        MenuBarExtra("Huefold", systemImage: "folder.fill") {
            MenuContent().environmentObject(model)
        }
    }
}
