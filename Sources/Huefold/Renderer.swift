import AppKit
import HuefoldCore

extension RGB {
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? .gray
        self.init(r: Double(c.redComponent), g: Double(c.greenComponent), b: Double(c.blueComponent))
    }
}

/// Draws Huefold's own folder artwork on a 1024-point canvas.
enum Renderer {
    static func icon(for style: FolderStyle) -> NSImage {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        for pixels in [16, 32, 64, 128, 256, 512, 1024] {
            if let rep = bitmap(style, pixels: pixels) { image.addRepresentation(rep) }
        }
        return image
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
        draw(style)
        NSGraphicsContext.restoreGraphicsState()
        rep.size = NSSize(width: 512, height: 512)
        return rep
    }

    private static func draw(_ style: FolderStyle) {
        let color = style.color

        // Back panel with its tab.
        let back = NSBezierPath(roundedRect: NSRect(x: 64, y: 140, width: 896, height: 660), xRadius: 72, yRadius: 72)
        back.append(NSBezierPath(roundedRect: NSRect(x: 64, y: 700, width: 390, height: 170), xRadius: 64, yRadius: 64))
        back.windingRule = .nonZero
        color.shaded(-0.22).nsColor.setFill()
        back.fill()

        // A sheet peeking out.
        color.shaded(0.75).nsColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: 108, y: 560, width: 808, height: 180), xRadius: 40, yRadius: 40).fill()

        // Front panel.
        let front = NSBezierPath(roundedRect: NSRect(x: 64, y: 140, width: 896, height: 540), xRadius: 72, yRadius: 72)
        NSGradient(starting: color.shaded(0.18).nsColor, ending: color.shaded(-0.04).nsColor)?
            .draw(in: front, angle: -90)

        drawGlyph(style, in: NSRect(x: 64, y: 140, width: 896, height: 540))
    }

    private static func drawGlyph(_ style: FolderStyle, in panel: NSRect) {
        let side = min(max(CGFloat(style.scale), 0.4), 1.5) * 300
        let box = NSRect(x: panel.midX - side / 2, y: panel.midY - side / 2, width: side, height: side)

        switch style.glyph {
        case .none:
            return
        case .emoji(let text):
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: side * 0.85)]
            let string = NSAttributedString(string: text, attributes: attributes)
            let size = string.size()
            string.draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
        case .image(let path):
            guard let picture = NSImage(contentsOfFile: path) else { return }
            picture.draw(in: fit(picture.size, into: box))
        case .symbol(let name):
            let configuration = NSImage.SymbolConfiguration(pointSize: side, weight: .semibold)
            guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)
            else { return }
            let ink: NSColor
            switch style.tone {
            case .tonal: ink = style.color.shaded(-0.38).nsColor
            case .white: ink = .white
            case .custom: ink = style.glyphColor.nsColor
            }
            let tinted = NSImage(size: symbol.size, flipped: false) { rect in
                symbol.draw(in: rect)
                ink.set()
                rect.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: fit(symbol.size, into: box))
        }
    }

    private static func fit(_ size: NSSize, into box: NSRect) -> NSRect {
        guard size.width > 0, size.height > 0 else { return box }
        let ratio = min(box.width / size.width, box.height / size.height)
        let width = size.width * ratio, height = size.height * ratio
        return NSRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }
}
