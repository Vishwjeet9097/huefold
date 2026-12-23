import AppKit
import HuefoldCore
import ServiceManagement
import SwiftUI

struct HistoryPage: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        if model.history.isEmpty {
            ContentUnavailableView("Nothing styled yet", systemImage: "clock",
                                   description: Text("Folders you change appear here."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 14)], spacing: 14) {
                    ForEach(model.history.prefix(200)) { entry in
                        Button {
                            open(entry)
                        } label: {
                            VStack(spacing: 6) {
                                Image(nsImage: Renderer.preview(entry.style))
                                    .resizable()
                                    .frame(width: 96, height: 96)
                                Text((entry.path as NSString).lastPathComponent).lineLimit(1)
                                Text(entry.date, style: .date).font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(.background.opacity(0.55), in: RoundedRectangle(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                        .help(entry.path)
                    }
                }
                .padding(20)
            }
        }
    }

    private func open(_ entry: HistoryEntry) {
        model.draft = entry.style
        model.page = .home
        let url = URL(fileURLWithPath: entry.path, isDirectory: true)
        if AppModel.isPlainFolder(url) { model.add([url]) }
    }
}

struct SettingsPage: View {
    @EnvironmentObject var model: AppModel
    @State private var atLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section("Folder Watcher") {
                ForEach(model.watched, id: \.self) { path in
                    HStack {
                        Text(path).lineLimit(1).truncationMode(.head)
                        Spacer()
                        Button("Remove") { model.unwatch(path) }
                    }
                }
                Button("Add location…") { chooseFolders().forEach { model.watch($0) } }
                Toggle("Include nested folders", isOn: $model.nested)
                Toggle("Pause watching", isOn: $model.paused)
            }
            Section("General") {
                Toggle("Open Huefold at login", isOn: $atLogin)
                    .onChange(of: atLogin) { _, on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            model.status = "Login item: \(error.localizedDescription)"
                        }
                    }
                Button("Open Full Disk Access settings") {
                    let link = "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
                    if let url = URL(string: link) { NSWorkspace.shared.open(url) }
                }
            }
            Section("Credits") {
                Text("Icons by Lucide (ISC licence). Licence text is inside the app bundle.")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }
}
