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

    /// Positive amounts mix towards white, negative towards black.
    public func shaded(_ amount: Double) -> RGB {
        let target: Double = amount >= 0 ? 1 : 0
        let t = min(abs(amount), 1)
        return RGB(r: r + (target - r) * t, g: g + (target - g) * t, b: b + (target - b) * t)
    }
}

public enum Glyph: Codable, Hashable, Sendable {
    case none
    case symbol(String)
    case emoji(String)
    case image(String)
}

public enum Tone: String, Codable, CaseIterable, Sendable {
    case tonal, white, custom
}

public struct FolderStyle: Codable, Hashable, Sendable {
    public var color: RGB
    public var glyph: Glyph
    public var tone: Tone
    public var glyphColor: RGB
    public var scale: Double

    public init(color: RGB, glyph: Glyph = .none, tone: Tone = .tonal,
                glyphColor: RGB = RGB(hex: 0x1F2937), scale: Double = 1) {
        self.color = color
        self.glyph = glyph
        self.tone = tone
        self.glyphColor = glyphColor
        self.scale = scale
    }
}

public struct Swatch: Hashable, Sendable, Identifiable {
    public let name: String
    public let rgb: RGB
    public var id: String { name }
}

public enum Palette {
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
