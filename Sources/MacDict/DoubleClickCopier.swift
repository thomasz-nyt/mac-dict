import AppKit
import Carbon
import MacDictCore

/// For apps that do not report where their words are: selects the word with a double-click, copies
/// it and restores the clipboard. See docs/adr/0002.
@MainActor
struct DoubleClickCopier {
    func word(at point: CGPoint) async -> String? {
        doubleClick(at: point)
        // The app needs a moment to apply the selection before it can copy it.
        try? await Task.sleep(for: .milliseconds(80))
        let copied = await ClipboardCapture.text { pressCommandC() }
        return copied.flatMap(QueryNormalizer.normalize)
    }

    private func doubleClick(at point: CGPoint) {
        for clickCount in 1...2 {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
                event?.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    private func pressCommandC() {
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }
}
