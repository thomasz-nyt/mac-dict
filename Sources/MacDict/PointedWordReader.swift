import AppKit
import ApplicationServices
import MacDictCore

struct PointedWordReader {
    enum Outcome {
        case word(String)
        case nothingThere
        /// `plainTextPoint` is set when the pointer is on plain text, which is safe to double-click.
        case positionsUnavailable(plainTextPoint: CGPoint?)
    }

    private static let chromiumBrowsers: Set<String> = [
        "com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac",
        "com.brave.Browser", "company.thebrowser.Browser"
    ]

    /// Chromium and Electron apps report text positions only after being asked, and take a moment
    /// to build them, so this runs when an app comes forward rather than on the first tap.
    func requestTextPositions(from application: NSRunningApplication) {
        guard AXIsProcessTrusted() else { return }
        let element = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        // This one can disturb window managers, so only browsers that need it get it.
        guard Self.chromiumBrowsers.contains(application.bundleIdentifier ?? "") else { return }
        AXUIElementSetAttributeValue(element, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    func wordUnderPointer() -> Outcome {
        guard var point = CGEvent(source: nil)?.location else { return .nothingThere }
        // Selected text can be left over from earlier, so it counts only when pointed at.
        if let selected = selectedText(at: point) { return .word(selected) }

        var found: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &found)
        guard let element = found,
              let text = attribute(element, kAXValueAttribute) as? String else {
            return .nothingThere
        }

        let isPlainText = attribute(element, kAXRoleAttribute) as? String == kAXStaticTextRole
        let unavailable = Outcome.positionsUnavailable(plainTextPoint: isPlainText ? point : nil)

        switch WordLocator.word(in: text, at: point, bounds: { bounds(of: $0, in: element) }) {
        case .word(let word):
            return .word(word)
        case .nothingThere:
            return .nothingThere
        case .positionsUnavailable:
            guard let value = AXValueCreate(.cgPoint, &point),
                  let result = parameterized(element, kAXRangeForPositionParameterizedAttribute, value) else {
                return unavailable
            }
            var range = CFRange()
            AXValueGetValue(result as! AXValue, .cfRange, &range)
            // Some apps answer 0 for every point, which would always return the first word.
            guard range.location > 0,
                  let word = WordLocator.word(in: text, atCharacter: range.location) else {
                return unavailable
            }
            return .word(word)
        }
    }

    private func selectedText(at point: CGPoint) -> String? {
        guard let focused = attribute(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute) else {
            return nil
        }
        let element = focused as! AXUIElement
        guard let text = attribute(element, kAXSelectedTextAttribute) as? String,
              let rangeValue = attribute(element, kAXSelectedTextRangeAttribute) else {
            return nil
        }
        var range = CFRange()
        AXValueGetValue(rangeValue as! AXValue, .cfRange, &range)
        let selection = NSRange(location: range.location, length: range.length)
        guard bounds(of: selection, in: element)?.contains(point) == true else { return nil }
        return QueryNormalizer.normalize(text)
    }

    private func bounds(of range: NSRange, in element: AXUIElement) -> CGRect? {
        var characters = CFRange(location: range.location, length: range.length)
        guard let value = AXValueCreate(.cfRange, &characters),
              let result = parameterized(element, kAXBoundsForRangeParameterizedAttribute, value) else {
            return nil
        }
        var frame = CGRect.zero
        AXValueGetValue(result as! AXValue, .cgRect, &frame)
        return frame
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private func parameterized(_ element: AXUIElement, _ name: String, _ parameter: AnyObject) -> AnyObject? {
        var value: AnyObject?
        let error = AXUIElementCopyParameterizedAttributeValue(element, name as CFString, parameter, &value)
        return error == .success ? value : nil
    }
}
