import XCTest
@testable import HuefoldCore

final class CoreTests: XCTestCase {
    private func library() throws -> IconLibrary {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return IconLibrary(data: try Data(contentsOf: root.appendingPathComponent("Resources/lucide.json")))
    }

    func testMatchesFolderNames() {
        XCTAssertEqual(SmartIcon.icon(for: "Photos 2026"), "image")
        XCTAssertEqual(SmartIcon.icon(for: "clientInvoices"), "indian-rupee")
        XCTAssertEqual(SmartIcon.icon(for: "Téléchargements"), "download")
        XCTAssertEqual(SmartIcon.icon(for: "MEV-AWS Cred"), "key-round")
        XCTAssertNil(SmartIcon.icon(for: "qwzx"))
    }

    func testEveryRuleIconIsBundled() throws {
        let icons = try library()
        XCTAssertGreaterThan(icons.names.count, 1500)
        for name in SmartIcon.allIcons { XCTAssertTrue(icons.contains(name), name) }
        for name in icons.names { XCTAssertFalse(icons.commands(for: name).isEmpty, name) }
    }

    func testSearchAndSuggestion() throws {
        let icons = try library()
        XCTAssertTrue(icons.search("camera").contains("camera"))
        XCTAssertEqual(icons.suggestion(for: "rocket"), "rocket")
    }

    func testPathParsing() {
        XCTAssertEqual(PathCommand.parse("M 1 2 L 3 4 Z"), [.move(1, 2), .line(3, 4), .close])
    }

    func testColourConversion() {
        let color = RGB(hexString: "#41A8E0")!
        let again = RGB(hue: color.hue, saturation: color.saturation, lightness: color.lightness)
        XCTAssertEqual(again.hexString, "41A8E0")
    }

    func testSmartColorAvoidsUsedHue() {
        let first = SmartColor.pick(name: "a", avoiding: [])
        let second = SmartColor.pick(name: "a", avoiding: [first.hue])
        XCTAssertNotEqual(first, second)
    }

    func testWatchRules() {
        XCTAssertTrue(WatchRules.shouldStyle(name: "Projects"))
        XCTAssertFalse(WatchRules.shouldStyle(name: "untitled folder 2"))
        XCTAssertFalse(WatchRules.shouldStyle(name: ".git"))
        XCTAssertFalse(WatchRules.shouldStyle(name: "node_modules"))
        XCTAssertFalse(WatchRules.shouldStyle(name: "Demo.app"))
    }

    func testVersionOneHistoryStillLoads() throws {
        let old = #"{"color":{"r":1,"g":0,"b":0},"glyph":{"symbol":{"_0":"folder"}},"tone":"tonal","glyphColor":{"r":0,"g":0,"b":0},"scale":1}"#
        let style = try JSONDecoder().decode(FolderStyle.self, from: Data(old.utf8))
        XCTAssertEqual(style.tone, .vibrant)
        XCTAssertNil(style.intensity)
    }
}
