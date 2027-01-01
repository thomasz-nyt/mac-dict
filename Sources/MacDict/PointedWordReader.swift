import AppKit
import ApplicationServices
import MacDictCore

struct PointedWordReader {
    struct ClickTarget {
        let point: CGPoint
        let processID: pid_t
    }

    enum Outcome {
        case word(String)
        case nothingThere
        /// `target` is set when the pointer is on text that is safe to double-click.
        case positionsUnavailable(target: ClickTarget?)
        /// The app exposes no text at all, so only what the user selected can be copied from it.
        case selectionOnly(processID: pid_t)
    }

    // Programs inside a terminal react to clicks, so these are never double-clicked.
    private static let selectionOnlyApps: Set<String> = ["dev.herdr.app"]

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
        guard let point = CGEvent(source: nil)?.location else { return .nothingThere }
        // Selected text can be left over from earlier, so it counts only when pointed at.
        let selected = selectedText(at: point)

        var found: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &found)
        guard let element = found else { return .nothingThere }
        var processID: pid_t = 0
        if AXUIElementGetPid(element, &processID) == .success,
           let bundle = NSRunningApplication(processIdentifier: processID)?.bundleIdentifier,
           Self.selectionOnlyApps.contains(bundle) {
            return .selectionOnly(processID: processID)
        }
        switch word(in: element, at: point) {
        case .word(let word):
            // A selection's frame can also cover words outside it, so it must contain this one.
            guard let selected, selected.contains(word) else { return .word(word) }
            return .word(selected)
        case let other:
            return selected.map(Outcome.word) ?? other
        }
    }

    private func word(in element: AXUIElement, at point: CGPoint) -> Outcome {
        guard let text = attribute(element, kAXValueAttribute) as? String else { return .nothingThere }

        switch WordLocator.word(in: text, at: point, bounds: { bounds(of: $0, in: element) }) {
        case .word(let word):
            return .word(word)
        case .nothingThere:
            return .nothingThere
        case .positionsUnavailable:
            var position = point
            if let value = AXValueCreate(.cgPoint, &position),
               let result = parameterized(element, kAXRangeForPositionParameterizedAttribute, value) {
                var range = CFRange()
                AXValueGetValue(result as! AXValue, .cfRange, &range)
                // Some apps answer 0 for every point, which would always return the first word.
                if range.location > 0, let word = WordLocator.word(in: text, atCharacter: range.location) {
                    return .word(word)
                }
            }
            return .positionsUnavailable(target: clickTarget(element, at: point))
        }
    }

    private func clickTarget(_ element: AXUIElement, at point: CGPoint) -> ClickTarget? {
        var chain: [ClickSafety.Element] = []
        var current: AXUIElement? = element
        while let item = current, chain.count < 30 {
            var actions: CFArray?
            AXUIElementCopyActionNames(item, &actions)
            let role = attribute(item, kAXRoleAttribute) as? String ?? ""
            chain.append(ClickSafety.Element(role: role, actions: actions as? [String] ?? []))
            current = attribute(item, kAXParentAttribute).map { $0 as! AXUIElement }
        }
        var processID: pid_t = 0
        guard ClickSafety.canDoubleClick(chain),
              AXUIElementGetPid(element, &processID) == .success else {
            return nil
        }
        return ClickTarget(point: point, processID: processID)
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
