import AppKit
import HuefoldCore
import SwiftUI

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
        Group {
            switch model.page {
            case .home:
                HStack(spacing: 14) {
                    FolderCanvas()
                    Inspector()
                        .frame(width: 390)
                        .glassPanel(26)
                }
                .padding(14)
            case .history:
                HistoryPage()
            case .settings:
                SettingsPage()
            }
        }
        .disabled(model.result != nil)
        .overlay {
            if let result = model.result {
                ResultScreen(result: result)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(.spring(duration: 0.35), value: model.result)
        .frame(minWidth: 900, minHeight: 640)
        .background(Backdrop(color: Color(nsColor: model.draft.folderColor.nsColor)))
        .dropDestination(for: URL.self) { urls, _ in
            model.page = .home
            model.add(urls)
            return true
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    if model.page == .home { model.clear() } else { model.page = .home }
                } label: {
                    Label("Back", systemImage: "chevron.left")
                }
                .disabled(model.page == .home && model.folders.isEmpty)
                .help(model.page == .home ? "Clear the folder list" : "Back to folders")
            }
            ToolbarItemGroup(placement: .primaryAction) {
                pageButton(.home, "Home", "house")
                pageButton(.history, "History", "clock.arrow.circlepath")
                pageButton(.settings, "Settings", "gearshape")
            }
        }
        .onAppear { model.openMainWindow = { openWindow(id: "main") } }
    }

    private func pageButton(_ page: Page, _ title: String, _ symbol: String) -> some View {
        Button {
            model.page = page
        } label: {
            Label(title, systemImage: model.page == page && page != .history ? "\(symbol).fill" : symbol)
        }
        .help(title)
    }
}

/// Soft colour behind the window so the glass has something to refract.
struct Backdrop: View {
    let color: Color

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(colors: [color.opacity(0.30), .clear], center: .topTrailing, startRadius: 0, endRadius: 720)
            RadialGradient(colors: [color.opacity(0.16), .clear], center: .bottomLeading, startRadius: 0, endRadius: 620)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.35), value: color)
    }
}

struct FolderCanvas: View {
    @EnvironmentObject var model: AppModel
    @State private var confirmReset = false

    private var parent: URL? { model.folders.first?.deletingLastPathComponent() }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(parent.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "Huefold")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                Spacer()
                GlassGroup {
                    HStack(spacing: 8) {
                        Button { model.auto() } label: { Label("Auto", systemImage: "wand.and.stars") }
                            .help("Suggest a colour and icon from each folder name")
                        Button { confirmReset = true } label: { Label("Reset", systemImage: "trash") }
                            .help("Restore the default folder icon")
                        Button { model.shuffleColors() } label: { Label("Colors", systemImage: "shuffle") }
                            .help("Shuffle colours")
                    }
                    .glassButton()
                    .controlSize(.large)
                    .disabled(model.targets.isEmpty)
                }
            }

            if model.folders.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 170), spacing: 14)], spacing: 14) {
                        ForEach(model.folders, id: \.self) { FolderCard(url: $0) }
                    }
                    .padding(3)

                    HStack(spacing: 10) {
                        if let parent {
                            Button {
                                let selected = model.selection
                                model.addSubfolders(of: parent)
                                model.selection = selected
                            } label: {
                                Label("Show other folders in “\(parent.lastPathComponent)”", systemImage: "folder.badge.plus")
                            }
                        }
                        Button("Add folders…") { model.add(chooseFolders()) }
                        if model.folders.count > 1 {
                            Button("Select all") { model.selection = Set(model.folders) }
                        }
                    }
                    .glassButton()
                    .padding(.top, 18)
                }
            }

            Text(model.status)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .confirmationDialog("Restore the default icon on \(model.targets.count) folder(s)?", isPresented: $confirmReset) {
            Button("Restore", role: .destructive) { model.restore(model.targets) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(nsImage: Renderer.preview(FolderStyle(color: model.draft.color, glyph: .lucide("sparkles"))))
                .resizable()
                .frame(width: 128, height: 128)
            Text("Drop folders here").font(.title2.weight(.semibold))
            Text("Or choose them, then press Auto.").foregroundStyle(.secondary)
            Button("Choose folders…") { model.add(chooseFolders()) }
                .glassButton(prominent: true)
                .controlSize(.large)
        }
        .padding(40)
        .glassPanel(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct FolderCard: View {
    @EnvironmentObject var model: AppModel
    let url: URL

    private var selected: Bool { model.selection.contains(url) }

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: 104, height: 104)
                .id("\(url.path)-\(model.revision)")
            Text(url.lastPathComponent)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(.background.opacity(selected ? 0.75 : 0.4), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(selected ? Color.accentColor : .primary.opacity(0.06), lineWidth: selected ? 2 : 1))
        .overlay(alignment: .topTrailing) {
            Button { model.remove(url) } label: {
                Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(7)
            .help("Remove from list")
        }
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture { model.select(url, extending: NSEvent.modifierFlags.contains(.command)) }
    }

    /// A pending style is previewed; otherwise show what Finder shows now.
    private var image: NSImage {
        if let style = model.pending[url] { return Renderer.preview(style) }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
