import AppKit
import HuefoldCore
import SwiftUI
import UniformTypeIdentifiers

struct Inspector: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            PillTabs(items: ["Color", "Icon", "Details"], selection: $model.tab)

            Group {
                switch model.tab {
                case "Icon": IconTab()
                case "Details": DetailsTab()
                default: ColorTab()
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)

            HStack(spacing: 12) {
                Button { export() } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .controlSize(.large)
                .help("Save this icon as a PNG")

                Button {
                    model.change()
                } label: {
                    Text(model.targets.count == 1 ? "Change 1 icon" : "Change \(model.targets.count) icons")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(model.targets.isEmpty || model.busy)
            }
        }
        .padding(18)
    }

    private func export() {
        let style = model.targets.first.map { model.style(for: $0) } ?? model.draft
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Folder icon.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Renderer.png(style)?.write(to: url)
            model.status = "Saved \(url.lastPathComponent)."
        } catch {
            model.status = "Could not save: \(error.localizedDescription)"
        }
    }
}

struct ColorTab: View {
    @EnvironmentObject var model: AppModel
    @State private var hex = ""
    /// Kept while dragging so greys do not lose their hue.
    @State private var hsl = (h: 0.0, s: 0.0, l: 0.0)

    private let grid = [GridItem(.adaptive(minimum: 28), spacing: 7)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(color(model.draft.folderColor))
                        .frame(width: 30, height: 30)
                    TextField("Hex", text: $hex)
                        .textFieldStyle(.plain)
                        .font(.body.monospaced())
                        .frame(width: 70)
                        .onSubmit { if let value = RGB(hexString: hex) { set(value) } else { sync() } }
                    Spacer()
                    ForEach(1...5, id: \.self) { level in
                        Button {
                            model.edit { $0.intensity = level }
                        } label: {
                            Circle()
                                .fill(color(FolderStyle(color: model.draft.color, intensity: level).folderColor))
                                .frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.primary,
                                    lineWidth: (model.draft.intensity ?? 3) == level ? 2 : 0))
                        }
                        .buttonStyle(.plain)
                        .help("Intensity \(level)")
                    }
                }

                slider("Hue", value: hsl.h, scale: 360,
                       stops: stride(from: 0.0, through: 1.0, by: 1.0 / 6).map { RGB(hue: $0, saturation: 0.9, lightness: 0.55) }) {
                    hsl.h = min($0, 0.999)
                }
                slider("Saturation", value: hsl.s, scale: 100,
                       stops: [0, 1].map { RGB(hue: hsl.h, saturation: $0, lightness: 0.55) }) { hsl.s = $0 }
                slider("Lightness", value: hsl.l, scale: 100,
                       stops: [0, 0.5, 1].map { RGB(hue: hsl.h, saturation: hsl.s, lightness: $0) }) { hsl.l = $0 }

                if !model.recents.isEmpty {
                    Text("Recently used").font(.subheadline).foregroundStyle(.secondary)
                    dots(model.recents)
                }
                Text("Presets").font(.subheadline).foregroundStyle(.secondary)
                dots(Palette.presets)
            }
            .padding(3)
        }
        .onAppear { sync() }
        .onChange(of: model.draft.color) { _, _ in sync() }
    }

    private func color(_ rgb: RGB) -> Color { Color(nsColor: rgb.nsColor) }

    private func set(_ value: RGB) { model.edit { $0.color = value } }

    private func sync() {
        let current = model.draft.color
        hex = current.hexString
        if RGB(hue: hsl.h, saturation: hsl.s, lightness: hsl.l).hexString != current.hexString {
            hsl = (current.hue, current.saturation, current.lightness)
        }
    }

    private func slider(_ name: String, value: Double, scale: Double, stops: [RGB],
                        update: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 12) {
            GeometryReader { area in
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: stops.map(color), startPoint: .leading, endPoint: .trailing))
                    Circle()
                        .strokeBorder(.white, lineWidth: 3)
                        .shadow(radius: 2)
                        .frame(width: 24, height: 24)
                        .offset(x: value * (area.size.width - 24))
                }
                .contentShape(Capsule())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    update(min(max((drag.location.x - 12) / (area.size.width - 24), 0), 1))
                    set(RGB(hue: hsl.h, saturation: hsl.s, lightness: hsl.l))
                })
            }
            .frame(height: 24)
            Text("\(Int((value * scale).rounded()))")
                .monospacedDigit()
                .frame(width: 34, alignment: .trailing)
        }
        .accessibilityElement()
        .accessibilityLabel(name)
        .accessibilityValue("\(Int((value * scale).rounded()))")
        .accessibilityAdjustableAction { direction in
            update(min(max(value + (direction == .increment ? 0.05 : -0.05), 0), 1))
            set(RGB(hue: hsl.h, saturation: hsl.s, lightness: hsl.l))
        }
    }

    private func dots(_ colors: [RGB]) -> some View {
        LazyVGrid(columns: grid, spacing: 7) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, rgb in
                Button { set(rgb) } label: {
                    Circle()
                        .fill(color(rgb))
                        .frame(width: 26, height: 26)
                        .overlay(Circle().strokeBorder(.primary.opacity(model.draft.color == rgb ? 0.9 : 0.1),
                                                       lineWidth: model.draft.color == rgb ? 2 : 1))
                }
                .buttonStyle(.plain)
                .help(rgb.hexString)
            }
        }
    }
}

/// A Lucide icon as a SwiftUI shape, so the picker stays sharp.
struct LucideShape: Shape {
    let name: String

    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x * unit, y: rect.minY + y * unit)
        }
        var path = Path()
        for command in Library.lucide.commands(for: name) {
            switch command {
            case .move(let x, let y): path.move(to: point(x, y))
            case .line(let x, let y): path.addLine(to: point(x, y))
            case .curve(let a, let b, let c, let d, let x, let y):
                path.addCurve(to: point(x, y), control1: point(a, b), control2: point(c, d))
            case .close: path.closeSubpath()
            }
        }
        return path
    }
}

struct GlyphView: View {
    let glyph: Glyph
    var size: CGFloat = 22

    var body: some View {
        Group {
            switch glyph {
            case .none: Image(systemName: "nosign").font(.system(size: size * 0.9))
            case .lucide(let name):
                LucideShape(name: name)
                    .stroke(style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
            case .symbol(let name): Image(systemName: name).font(.system(size: size * 0.85))
            case .emoji(let text): Text(text).font(.system(size: size * 0.9))
            case .image(let path):
                if let picture = NSImage(contentsOfFile: path) {
                    Image(nsImage: picture).resizable().scaledToFit()
                } else {
                    Image(systemName: "photo")
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct IconTab: View {
    @EnvironmentObject var model: AppModel
    @State private var mode = "Search"
    @State private var source = "Lucide"
    @State private var query = ""

    private let grid = [GridItem(.adaptive(minimum: 34), spacing: 6)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PillTabs(items: ["Suggested", "Search", "Custom"], selection: $mode)
            switch mode {
            case "Suggested":
                icons(suggestions)
            case "Custom":
                Button("Choose an image…") { chooseImage() }
                    .controlSize(.large)
                Text("PNG images with a transparent background work best.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            default:
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search an icon", text: $query).textFieldStyle(.plain)
                }
                .padding(9)
                .background(.primary.opacity(0.06), in: Capsule())
                PillTabs(items: ["Lucide", "SF Symbols", "Emojis"], selection: $source)
                icons(results)
            }
        }
    }

    private var results: [Glyph] {
        let needle = query.lowercased().trimmingCharacters(in: .whitespaces)
        switch source {
        case "SF Symbols":
            return Library.symbols.filter { needle.isEmpty || $0.contains(needle) }.map(Glyph.symbol)
        case "Emojis":
            return EmojiList.all.filter { needle.isEmpty || $0.name.contains(needle) }.map { Glyph.emoji($0.emoji) }
        default:
            return Library.lucide.search(needle).map(Glyph.lucide)
        }
    }

    private var suggestions: [Glyph] {
        var names: [String] = []
        for url in model.targets.prefix(8) {
            let folder = url.lastPathComponent
            var found = Library.lucide.suggestion(for: folder).map { [$0] } ?? []
            for word in SmartIcon.tokens(folder) where word.count >= 3 {
                found += Library.lucide.search(word).prefix(12)
            }
            names += found.filter { !names.contains($0) }
        }
        if names.isEmpty { names = SmartIcon.allIcons }
        return names.map(Glyph.lucide)
    }

    private func icons(_ glyphs: [Glyph]) -> some View {
        ScrollView {
            LazyVGrid(columns: grid, spacing: 6) {
                cell(.none)
                ForEach(glyphs, id: \.self) { cell($0) }
            }
            .padding(2)
        }
    }

    private func cell(_ glyph: Glyph) -> some View {
        Button {
            model.edit { $0.glyph = glyph }
        } label: {
            GlyphView(glyph: glyph)
                .frame(width: 34, height: 34)
                .background(.primary.opacity(model.draft.glyph == glyph ? 0.14 : 0),
                            in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label(glyph))
    }

    private func label(_ glyph: Glyph) -> String {
        switch glyph {
        case .none: return "No icon"
        case .lucide(let name), .symbol(let name): return name
        case .emoji(let text): return text
        case .image(let path): return path
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { model.edit { $0.glyph = .image(url.path) } }
    }
}

struct DetailsTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 22) {
            GlyphView(glyph: model.draft.glyph, size: 80)
                .frame(width: 130, height: 130)
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [5])))

            LabeledContent("Size") {
                Slider(value: Binding(get: { model.draft.scale },
                                      set: { value in model.edit { $0.scale = value } }),
                       in: 0.4...1.5)
            }

            Picker("Style", selection: Binding(get: { model.draft.tone },
                                               set: { value in model.edit { $0.tone = value } })) {
                ForEach(Tone.allCases, id: \.self) { Text($0.title).tag($0) }
            }

            if model.draft.tone == .custom {
                ColorPicker("Icon colour", selection: Binding(
                    get: { Color(nsColor: model.draft.glyphColor.nsColor) },
                    set: { value in model.edit { $0.glyphColor = RGB(NSColor(value)) } }),
                    supportsOpacity: false)
            }
        }
        .padding(.top, 6)
    }
}
