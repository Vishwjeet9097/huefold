import AppKit
import HuefoldCore

extension RGB {
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? .gray
        self.init(r: Double(c.redComponent), g: Double(c.greenComponent), b: Double(c.blueComponent))
    }
}

enum Library {
    static let lucide: IconLibrary = {
        let url = Bundle.main.url(forResource: "lucide", withExtension: "json")
        return IconLibrary(data: url.flatMap { try? Data(contentsOf: $0) } ?? Data())
    }()

    /// SF Symbol names, read from the system. Falls back to a short list if that file moves.
    static let symbols: [String] = {
        let path = "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/symbol_order.plist"
        if let names = NSArray(contentsOfFile: path) as? [String], !names.isEmpty { return names }
        return ["folder.fill", "star.fill", "heart.fill", "house.fill", "doc.fill", "photo.fill",
                "music.note", "film", "lock.fill", "key.fill", "cart.fill", "globe", "book.fill"]
    }()
}

/// Draws Huefold's own folder artwork on a 1024-unit canvas.
enum Renderer {
    /// One representation per Finder size. Each must report its own point size, or Finder
    /// scales up a small bitmap and the icon looks blurred.
    static func icon(for style: FolderStyle) -> NSImage {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                if let rep = bitmap(style, pixels: points * scale) {
                    rep.size = NSSize(width: points, height: points)
                    image.addRepresentation(rep)
                }
            }
        }
        return image
    }

    private static let cache = NSCache<NSString, NSImage>()

    /// A single sharp bitmap for use inside the app.
    static func preview(_ style: FolderStyle) -> NSImage {
        let key = String(describing: style) as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image = NSImage(size: NSSize(width: 256, height: 256))
        if let rep = bitmap(style, pixels: 512) {
            rep.size = image.size
            image.addRepresentation(rep)
        }
        cache.setObject(image, forKey: key)
        return image
    }

    static func png(_ style: FolderStyle, pixels: Int = 1024) -> Data? {
        bitmap(style, pixels: pixels)?.representation(using: .png, properties: [:])
    }

    private static func bitmap(_ style: FolderStyle, pixels: Int) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: rep)
        else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        let scale = CGFloat(pixels) / 1024
        context.cgContext.scaleBy(x: scale, y: scale)
        draw(style, small: pixels <= 64)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    private static func draw(_ style: FolderStyle, small: Bool) {
        let color = style.folderColor

        let back = NSBezierPath(roundedRect: NSRect(x: 56, y: 132, width: 912, height: 680), xRadius: 84, yRadius: 84)
        back.append(NSBezierPath(roundedRect: NSRect(x: 56, y: 712, width: 400, height: 180), xRadius: 76, yRadius: 76))
        back.windingRule = .nonZero
        NSGradient(starting: color.shaded(-0.1).nsColor, ending: color.shaded(-0.26).nsColor)?
            .draw(in: back, angle: -90)

        if !small {
            color.shaded(0.78).nsColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: 104, y: 560, width: 816, height: 190), xRadius: 44, yRadius: 44).fill()
        }

        let panel = NSRect(x: 56, y: 132, width: 912, height: 560)
        let front = NSBezierPath(roundedRect: panel, xRadius: 84, yRadius: 84)
        NSGradient(starting: color.shaded(0.24).nsColor, ending: color.shaded(-0.02).nsColor)?
            .draw(in: front, angle: -90)

        // A thin highlight along the top edge, like a glass lip.
        NSColor.white.withAlphaComponent(0.55).setStroke()
        let lip = NSBezierPath()
        lip.move(to: NSPoint(x: panel.minX + 70, y: panel.maxY - 7))
        lip.line(to: NSPoint(x: panel.maxX - 70, y: panel.maxY - 7))
        lip.lineWidth = 9
        lip.lineCapStyle = .round
        lip.stroke()

        drawGlyph(style, in: panel, small: small)
    }

    private static func drawGlyph(_ style: FolderStyle, in panel: NSRect, small: Bool) {
        let side = min(max(CGFloat(style.scale), 0.4), 1.5) * (small ? 380 : 320)
        let box = NSRect(x: panel.midX - side / 2, y: panel.midY - side / 2, width: side, height: side)
        let ink: NSColor
        switch style.tone {
        case .vibrant: ink = style.folderColor.shaded(-0.42).nsColor
        case .original: ink = NSColor(srgbRed: 0.13, green: 0.14, blue: 0.17, alpha: 1)
        case .white: ink = .white
        case .custom: ink = style.glyphColor.nsColor
        }

        switch style.glyph {
        case .none:
            return
        case .lucide(let name):
            let path = bezier(Library.lucide.commands(for: name), in: box)
            path.lineWidth = side / 24 * (small ? 2.6 : 2)
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            ink.setStroke()
            path.stroke()
        case .symbol(let name):
            var configuration = NSImage.SymbolConfiguration(pointSize: side, weight: .semibold)
            configuration = configuration.applying(style.tone == .original
                ? .preferringMulticolor() : .init(paletteColors: [ink, ink, ink]))
            guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)
            else { return }
            symbol.draw(in: fit(symbol.size, into: box))
        case .emoji(let text):
            let string = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: side * 0.85)])
            let size = string.size()
            string.draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
        case .image(let path):
            guard let picture = NSImage(contentsOfFile: path) else { return }
            picture.draw(in: fit(picture.size, into: box))
        }
    }

    /// Lucide uses a top-left origin, AppKit a bottom-left one.
    private static func bezier(_ commands: [PathCommand], in box: NSRect) -> NSBezierPath {
        let unit = box.width / 24
        func point(_ x: Double, _ y: Double) -> NSPoint {
            NSPoint(x: box.minX + CGFloat(x) * unit, y: box.maxY - CGFloat(y) * unit)
        }
        let path = NSBezierPath()
        for command in commands {
            switch command {
            case .move(let x, let y): path.move(to: point(x, y))
            case .line(let x, let y): path.line(to: point(x, y))
            case .curve(let a, let b, let c, let d, let x, let y):
                path.curve(to: point(x, y), controlPoint1: point(a, b), controlPoint2: point(c, d))
            case .close: path.close()
            }
        }
        return path
    }

    private static func fit(_ size: NSSize, into box: NSRect) -> NSRect {
        guard size.width > 0, size.height > 0 else { return box }
        let ratio = min(box.width / size.width, box.height / size.height)
        let width = size.width * ratio, height = size.height * ratio
        return NSRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }
}
