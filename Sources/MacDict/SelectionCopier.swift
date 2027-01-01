import AppKit
import ApplicationServices
import MacDictCore

/// For apps whose text cannot be read: copies it through the app's own Copy item and restores the
/// clipboard. See docs/adr/0002.
@MainActor
struct SelectionCopier {
    /// Selects the word with a double-click first.
    func word(at point: CGPoint, in processID: pid_t) async -> String? {
        doubleClick(at: point)
        // The app needs a moment to apply the selection before it can copy it.
        try? await Task.sleep(for: .milliseconds(150))
        return await selection(in: processID)
    }

    /// Reads what is already selected, without clicking.
    func selection(in processID: pid_t) async -> String? {
        // The app's own Copy item works with any keyboard layout and cannot reach another app.
        guard let copyItem = copyMenuItem(of: processID) else { return nil }
        // A generous wait, because a copy that lands after it would replace the clipboard for good.
        let copied = await ClipboardCapture.text(timeout: .milliseconds(1500)) {
            AXUIElementPerformAction(copyItem, kAXPressAction as CFString)
        }
        return copied.flatMap(QueryNormalizer.normalize)
    }

    private func doubleClick(at point: CGPoint) {
        for clickCount in 1...2 {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
                event?.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
                // A held Command or Shift would otherwise open a link or extend a selection.
                event?.flags = []
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    private func copyMenuItem(of processID: pid_t) -> AXUIElement? {
        guard let value = attribute(AXUIElementCreateApplication(processID), kAXMenuBarAttribute) else { return nil }
        let menus = children(value as! AXUIElement).flatMap(children)
        return menus.lazy.flatMap(children).first { item in
            attribute(item, kAXMenuItemCmdCharAttribute) as? String == "C"
                && attribute(item, kAXMenuItemCmdModifiersAttribute) as? Int == 0
        }
    }

    private func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
