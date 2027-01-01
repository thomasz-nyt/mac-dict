import XCTest
@testable import MacDictCore

final class ClickSafetyTests: XCTestCase {
    private func element(_ role: String, _ actions: [String] = []) -> ClickSafety.Element {
        ClickSafety.Element(role: role, actions: actions)
    }

    func testAllowsPlainTextInOrdinaryContainers() {
        let chain = [element("AXStaticText"), element("AXRow"), element("AXTable"), element("AXScrollArea"), element("AXWindow")]
        XCTAssertTrue(ClickSafety.canDoubleClick(chain))
    }

    func testRefusesTextThatBelongsToAControl() {
        for role in ["AXButton", "AXLink", "AXMenuItem", "AXCheckBox", "AXRadioGroup", "AXPopUpButton"] {
            XCTAssertFalse(ClickSafety.canDoubleClick([element("AXStaticText"), element(role)]), role)
        }
    }

    func testRefusesAnythingThatCanBePressed() {
        let chain = [element("AXStaticText"), element("AXGroup", ["AXPress"])]
        XCTAssertFalse(ClickSafety.canDoubleClick(chain))
    }

    func testRefusesWhenTheElementIsNotText() {
        XCTAssertFalse(ClickSafety.canDoubleClick([element("AXImage")]))
        XCTAssertFalse(ClickSafety.canDoubleClick([]))
    }
}
