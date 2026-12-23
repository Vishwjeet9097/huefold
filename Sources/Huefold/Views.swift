import AppKit
import HuefoldCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

@MainActor
func chooseFolders(multiple: Bool = true) -> [URL] {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = multiple
    return panel.runModal() == .OK ? panel.urls : []
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 220, ideal: 270)
        } detail: {
            Editor()
        }
        .frame(minWidth: 820, minHeight: 560)
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls)
            return true
        }
        .onAppear { model.openMainWindow = { openWindow(id: "main") } }
    }
}

struct Sidebar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        List(selection: $model.selection) {
            ForEach(model.folders, id: \.self) { url in
                HStack {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable()
                        .frame(width: 30, height: 30)
                        .id("\(url.path)-\(model.revision)")
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).lineLimit(1)
                        Text(url.deletingLastPathComponent().path)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.head)
                    }
                }
                .tag(url)
            }
        }
        .onDeleteCommand { model.removeSelected() }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button("Add…") { model.add(chooseFolders()) }
                Button("Add subfolders…") {
                    if let parent = chooseFolders(multiple: false).first { model.addSubfolders(of: parent) }
                }
                Spacer()
            }
            .padding(10)
        }
    }
}

struct Editor: View {
    @EnvironmentObject var model: AppModel
    @State private var tab = "Color"
    @State private var emoji = ""
    @State private var confirmSmart = false

    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: Renderer.icon(for: model.draft))
                .resizable()
                .frame(width: 190, height: 190)

            Picker("", selection: $tab) {
                ForEach(["Color", "Icon", "Details", "History"], id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 380)

            ScrollView {
                switch tab {
                case "Color": colors
                case "Icon": icons
                case "Details": details
                default: history
                }
            }

            HStack {
                Button("Smart style") {
                    if model.targets.count > 1 { confirmSmart = true } else { model.smart(model.targets) }
                }
                Button("Shuffle colours") { model.shuffle(model.targets) }
                Button("Restore default") { model.restore(model.targets) }
                Spacer()
                Button("Apply to selected") {
                    let style = model.draft
                    model.run(model.targets) { _ in style }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
            }
            .disabled(model.targets.isEmpty)

            Text(model.status)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .confirmationDialog("Smart style \(model.targets.count) folders?", isPresented: $confirmSmart) {
            Button("Style them") { model.smart(model.targets) }
        } message: {
            Text("Any custom icons on these folders will be replaced.")
        }
    }

    private let grid = [GridItem(.adaptive(minimum: 44), spacing: 10)]

    private var colors: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: grid, spacing: 10) {
                ForEach(Palette.swatches) { swatch in
                    Button {
                        model.draft.color = swatch.rgb
                    } label: {
                        Circle()
                            .fill(Color(nsColor: swatch.rgb.nsColor))
                            .frame(width: 36, height: 36)
                            .overlay(Circle().strokeBorder(.primary, lineWidth: model.draft.color == swatch.rgb ? 3 : 0))
                    }
                    .buttonStyle(.plain)
                    .help(swatch.name)
                }
            }
            ColorPicker("Any colour", selection: colorBinding(\.color), supportsOpacity: false)
        }
        .padding(4)
    }

    private var icons: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: grid, spacing: 10) {
                Button("None") { model.draft.glyph = .none }
                ForEach(SmartIcon.allSymbols, id: \.self) { name in
                    Button {
                        model.draft.glyph = .symbol(name)
                    } label: {
                        Image(systemName: name)
                            .font(.title2)
                            .frame(width: 36, height: 30)
                    }
                    .help(name)
                }
            }
            HStack {
                TextField("Emoji", text: $emoji)
                    .frame(width: 80)
                    .onChange(of: emoji) { _, value in
                        if let last = value.last { model.draft.glyph = .emoji(String(last)) }
                    }
                Button("Emoji picker") { NSApp.orderFrontCharacterPalette(nil) }
                    .help("Click in the emoji field first")
                Button("Image file…") { chooseImage() }
            }
        }
        .padding(4)
    }

    private var details: some View {
        Form {
            Picker("Symbol colour", selection: $model.draft.tone) {
                Text("Tonal").tag(Tone.tonal)
                Text("White").tag(Tone.white)
                Text("Custom").tag(Tone.custom)
            }
            if model.draft.tone == .custom {
                ColorPicker("Custom colour", selection: colorBinding(\.glyphColor), supportsOpacity: false)
            }
            Slider(value: $model.draft.scale, in: 0.4...1.5) { Text("Icon size") }
        }
        .padding(4)
    }

    private var history: some View {
        LazyVStack(alignment: .leading) {
            if model.history.isEmpty { Text("Nothing styled yet.").foregroundStyle(.secondary) }
            ForEach(model.history.prefix(100)) { entry in
                Button {
                    model.draft = entry.style
                } label: {
                    HStack {
                        Circle().fill(Color(nsColor: entry.style.color.nsColor)).frame(width: 14, height: 14)
                        Text((entry.path as NSString).lastPathComponent)
                        Spacer()
                        Text(entry.date, style: .date).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Load this style: \(entry.path)")
            }
        }
        .padding(4)
    }

    private func colorBinding(_ key: WritableKeyPath<FolderStyle, RGB>) -> Binding<Color> {
        Binding(
            get: { Color(nsColor: model.draft[keyPath: key].nsColor) },
            set: { model.draft[keyPath: key] = RGB(NSColor($0)) })
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { model.draft.glyph = .image(url.path) }
    }
}

struct SettingsView: View {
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
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 420)
    }
}
