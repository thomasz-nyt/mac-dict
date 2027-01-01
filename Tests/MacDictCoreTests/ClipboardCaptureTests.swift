import AppKit
import XCTest
@testable import MacDictCore

@MainActor
final class ClipboardCaptureTests: XCTestCase {
    private let pasteboard = NSPasteboard.withUniqueName()
    private let custom = NSPasteboard.PasteboardType("com.thomasznyt.macdict.test")

    override func tearDown() {
        pasteboard.releaseGlobally()
    }

    private func fillPasteboard() {
        let rich = NSPasteboardItem()
        rich.setString("earlier text", forType: .string)
        rich.setData(Data([1, 2, 3]), forType: custom)
        let second = NSPasteboardItem()
        second.setString("second item", forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([rich, second])
    }

    private func replaceContents(with text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func testReturnsTheCopiedTextAndRestoresEveryItemAndFormat() async {
        fillPasteboard()

        let copied = await ClipboardCapture.text(from: pasteboard) { replaceContents(with: "word") }

        XCTAssertEqual(copied, "word")
        XCTAssertEqual(pasteboard.pasteboardItems?.count, 2)
        XCTAssertEqual(pasteboard.pasteboardItems?.first?.string(forType: .string), "earlier text")
        XCTAssertEqual(pasteboard.pasteboardItems?.first?.data(forType: custom), Data([1, 2, 3]))
        XCTAssertEqual(pasteboard.pasteboardItems?.last?.string(forType: .string), "second item")
    }

    func testReturnsNothingAndLeavesTheClipboardAloneWhenNothingWasCopied() async {
        fillPasteboard()
        let before = pasteboard.changeCount

        let copied = await ClipboardCapture.text(from: pasteboard, timeout: .milliseconds(50)) {}

        XCTAssertNil(copied)
        XCTAssertEqual(pasteboard.changeCount, before)
    }

    func testRestoresAnEmptyClipboard() async {
        pasteboard.clearContents()

        _ = await ClipboardCapture.text(from: pasteboard) { replaceContents(with: "word") }

        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testNeverTouchesAClipboardMarkedAsPrivate() async {
        for marker in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"] {
            let item = NSPasteboardItem()
            item.setString("secret", forType: .string)
            item.setString("", forType: NSPasteboard.PasteboardType(marker))
            pasteboard.clearContents()
            pasteboard.writeObjects([item])
            let before = pasteboard.changeCount

            var didCopy = false
            let copied = await ClipboardCapture.text(from: pasteboard) { didCopy = true }

            XCTAssertNil(copied, marker)
            XCTAssertFalse(didCopy, marker)
            XCTAssertEqual(pasteboard.changeCount, before, marker)
        }
    }
}
