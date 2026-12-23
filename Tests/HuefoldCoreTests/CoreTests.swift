import XCTest
@testable import HuefoldCore

final class CoreTests: XCTestCase {
    func testMatchesFolderNames() {
        XCTAssertEqual(SmartIcon.symbol(for: "Photos 2026"), "photo.fill")
        XCTAssertEqual(SmartIcon.symbol(for: "clientInvoices"), "indianrupeesign.circle.fill")
        XCTAssertEqual(SmartIcon.symbol(for: "Téléchargements"), "arrow.down.circle.fill")
        XCTAssertNil(SmartIcon.symbol(for: "qwzx"))
    }

    func testTokens() {
        XCTAssertEqual(SmartIcon.tokens("clientInvoices_2026"), ["client", "invoices"])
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

    func testStyleRoundTrip() throws {
        let style = FolderStyle(color: RGB(hex: 0xFF0000), glyph: .emoji("🎵"))
        let data = try JSONEncoder().encode(style)
        XCTAssertEqual(try JSONDecoder().decode(FolderStyle.self, from: data), style)
    }
}
