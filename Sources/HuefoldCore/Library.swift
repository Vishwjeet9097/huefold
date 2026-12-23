import Foundation

public enum PathCommand: Equatable, Sendable {
    case move(Double, Double)
    case line(Double, Double)
    case curve(Double, Double, Double, Double, Double, Double)
    case close

    /// Reads the absolute "M x y L x y C x1 y1 x2 y2 x y Z" form written by make_lucide.py.
    public static func parse(_ data: String) -> [PathCommand] {
        let parts = data.split(separator: " ")
        var index = 0
        var commands: [PathCommand] = []
        func take(_ count: Int) -> [Double]? {
            guard index + count <= parts.count else { return nil }
            let values = parts[index..<index + count].compactMap { Double($0) }
            index += count
            return values.count == count ? values : nil
        }
        while index < parts.count {
            let letter = parts[index]
            index += 1
            switch letter {
            case "M": if let v = take(2) { commands.append(.move(v[0], v[1])) }
            case "L": if let v = take(2) { commands.append(.line(v[0], v[1])) }
            case "C": if let v = take(6) { commands.append(.curve(v[0], v[1], v[2], v[3], v[4], v[5])) }
            case "Z": commands.append(.close)
            default: break
            }
        }
        return commands
    }
}

/// The bundled Lucide icons, drawn on a 24 x 24 grid.
public struct IconLibrary: Sendable {
    private struct Entry: Decodable, Sendable {
        let t: String
        let d: String
    }

    private let entries: [String: Entry]
    public let names: [String]

    public init(data: Data) {
        entries = (try? JSONDecoder().decode([String: Entry].self, from: data)) ?? [:]
        names = entries.keys.sorted()
    }

    public func commands(for name: String) -> [PathCommand] {
        entries[name].map { PathCommand.parse($0.d) } ?? []
    }

    public func contains(_ name: String) -> Bool { entries[name] != nil }

    /// Name matches first, then tag matches.
    public func search(_ query: String) -> [String] {
        let needle = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return names }
        let byName = names.filter { $0.contains(needle) }
        let byTag = names.filter { !$0.contains(needle) && (entries[$0]?.t.lowercased().contains(needle) ?? false) }
        return byName + byTag
    }

    /// A rule match if there is one, otherwise an icon named or tagged like a word in the folder name.
    public func suggestion(for folder: String) -> String? {
        if let rule = SmartIcon.icon(for: folder) { return rule }
        let words = SmartIcon.tokens(folder).filter { $0.count >= 3 }.reversed()
        for word in words where entries[word] != nil { return word }
        for word in words {
            if let tagged = names.first(where: { entries[$0]!.t.lowercased().split(separator: " ").contains(Substring(word)) }) {
                return tagged
            }
        }
        return nil
    }
}

public enum EmojiList {
    public static let all: [(emoji: String, name: String)] = {
        let ranges: [ClosedRange<UInt32>] = [0x2600...0x27BF, 0x2B00...0x2BFF, 0x1F300...0x1F5FF,
                                             0x1F600...0x1F64F, 0x1F680...0x1F6FF, 0x1F900...0x1FAFF]
        return ranges.flatMap { $0 }.compactMap { value in
            guard let scalar = Unicode.Scalar(value), scalar.properties.isEmojiPresentation else { return nil }
            return (String(scalar), (scalar.properties.name ?? "").lowercased())
        }
    }()
}
