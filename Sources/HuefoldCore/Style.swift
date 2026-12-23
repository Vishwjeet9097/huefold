import Foundation

public struct RGB: Codable, Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    public init(hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }

    public init?(hexString: String) {
        let digits = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(hex: value)
    }

    public var hexString: String {
        String(format: "%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    /// Hue, saturation and lightness, each 0...1.
    public init(hue: Double, saturation: Double, lightness: Double) {
        let chroma = (1 - abs(2 * lightness - 1)) * saturation
        let sector = (hue - hue.rounded(.down)) * 6
        let second = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
        let base: (Double, Double, Double)
        switch Int(sector) {
        case 0: base = (chroma, second, 0)
        case 1: base = (second, chroma, 0)
        case 2: base = (0, chroma, second)
        case 3: base = (0, second, chroma)
        case 4: base = (second, 0, chroma)
        default: base = (chroma, 0, second)
        }
        let lift = lightness - chroma / 2
        self.init(r: base.0 + lift, g: base.1 + lift, b: base.2 + lift)
    }

    /// Hue in the range 0..<1. Greys return 0.
    public var hue: Double {
        let high = max(r, g, b), low = min(r, g, b)
        let delta = high - low
        guard delta > 0 else { return 0 }
        var h: Double
        if high == r {
            h = (g - b) / delta
        } else if high == g {
            h = (b - r) / delta + 2
        } else {
            h = (r - g) / delta + 4
        }
        h /= 6
        return h < 0 ? h + 1 : h
    }

    public var lightness: Double { (max(r, g, b) + min(r, g, b)) / 2 }

    public var saturation: Double {
        let span = 1 - abs(2 * lightness - 1)
        return span <= 0 ? 0 : min((max(r, g, b) - min(r, g, b)) / span, 1)
    }

    /// Positive amounts mix towards white, negative towards black.
    public func shaded(_ amount: Double) -> RGB {
        let target: Double = amount >= 0 ? 1 : 0
        let t = min(abs(amount), 1)
        return RGB(r: r + (target - r) * t, g: g + (target - g) * t, b: b + (target - b) * t)
    }
}

public enum Glyph: Codable, Hashable, Sendable {
    case none
    case lucide(String)
    case symbol(String)
    case emoji(String)
    case image(String)
}

public enum Tone: String, Codable, CaseIterable, Sendable {
    // "tonal" keeps history saved by version 1 readable.
    case vibrant = "tonal"
    case original, white, custom

    public var title: String {
        switch self {
        case .vibrant: return "Vibrant"
        case .original: return "Original"
        case .white: return "White"
        case .custom: return "Custom colour"
        }
    }
}

public struct FolderStyle: Codable, Hashable, Sendable {
    public var color: RGB
    public var glyph: Glyph
    public var tone: Tone
    public var glyphColor: RGB
    public var scale: Double
    /// 1 (softest) to 5 (deepest). Nil means 3.
    public var intensity: Int?

    public init(color: RGB, glyph: Glyph = .none, tone: Tone = .vibrant,
                glyphColor: RGB = RGB(hex: 0x1F2937), scale: Double = 1, intensity: Int? = nil) {
        self.color = color
        self.glyph = glyph
        self.tone = tone
        self.glyphColor = glyphColor
        self.scale = scale
        self.intensity = intensity
    }

    /// The folder colour after intensity is applied.
    public var folderColor: RGB {
        let amounts = [0.42, 0.22, 0, -0.14, -0.28]
        return color.shaded(amounts[min(max((intensity ?? 3) - 1, 0), 4)])
    }
}

public struct Swatch: Hashable, Sendable, Identifiable {
    public let name: String
    public let rgb: RGB
    public var id: String { name }
}

public enum Palette {
    /// The colours Smart style chooses from.
    public static let swatches: [Swatch] = [
        Swatch(name: "Coral", rgb: RGB(hex: 0xF4715F)),
        Swatch(name: "Tangerine", rgb: RGB(hex: 0xF79A3E)),
        Swatch(name: "Marigold", rgb: RGB(hex: 0xEFC13A)),
        Swatch(name: "Lime", rgb: RGB(hex: 0x9CC93F)),
        Swatch(name: "Fern", rgb: RGB(hex: 0x4FB56B)),
        Swatch(name: "Lagoon", rgb: RGB(hex: 0x2FB5A8)),
        Swatch(name: "Sky", rgb: RGB(hex: 0x41A8E0)),
        Swatch(name: "Cobalt", rgb: RGB(hex: 0x5A7BEA)),
        Swatch(name: "Iris", rgb: RGB(hex: 0x8B6BE3)),
        Swatch(name: "Orchid", rgb: RGB(hex: 0xC564C8)),
        Swatch(name: "Rose", rgb: RGB(hex: 0xEC6697)),
        Swatch(name: "Slate", rgb: RGB(hex: 0x7D8A9C)),
    ]

    /// Pastel, bright and deep rows of ten, shown as presets.
    public static let presets: [RGB] = {
        let hues: [Double] = [2, 24, 43, 78, 135, 172, 202, 226, 265, 326]
        let rows: [(Double, Double)] = [(0.78, 0.76), (0.80, 0.63), (0.72, 0.52), (0.62, 0.38)]
        var colors = rows.flatMap { row in
            hues.map { RGB(hue: $0 / 360, saturation: row.0, lightness: row.1) }
        }
        colors += [0.82, 0.62, 0.46, 0.30, 0.16].map { RGB(hue: 0.6, saturation: 0.12, lightness: $0) }
        return colors
    }()
}

/// A hash that stays the same between launches, unlike `Hasher`.
public func stableHash(_ text: String) -> UInt64 {
    text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
}

public enum SmartColor {
    /// Picks the palette colour furthest from the hues already used by neighbouring folders.
    public static func pick(name: String, avoiding hues: [Double]) -> RGB {
        let choices = Palette.swatches.filter { $0.name != "Slate" }.map(\.rgb)
        let start = Int(stableHash(name.lowercased()) % UInt64(choices.count))
        guard !hues.isEmpty else { return choices[start] }

        let rotated = Array(choices[start...] + choices[..<start])
        func clearance(_ color: RGB) -> Double {
            hues.map { used in
                let d = abs(color.hue - used)
                return min(d, 1 - d)
            }.min() ?? 1
        }
        var best = rotated[0]
        for color in rotated.dropFirst() where clearance(color) > clearance(best) + 0.0001 {
            best = color
        }
        return best
    }
}
