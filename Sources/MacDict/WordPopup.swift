import AppKit
import SwiftUI

/// A small card beside the pointer that never takes keyboard focus from the app being read.
@MainActor
final class WordPopup {
    private static let maximumHeight: CGFloat = 440

    private let panel: NSPanel
    private var dismissMonitor: Any?

    init() {
        panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
    }

    func show(_ content: WordPopupView) {
        let height = min(NSHostingView(rootView: content).fittingSize.height, Self.maximumHeight)
        let size = NSSize(width: WordPopupView.width, height: height)
        let card = ScrollView { content }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: size.width, height: size.height)
            // Solid, because a translucent card washes out over light pages and hides the speaker.
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(nsColor: .separatorColor)))
        panel.contentView = FirstClickHostingView(rootView: card)
        panel.setContentSize(size)
        panel.setFrameOrigin(origin(for: size, near: NSEvent.mouseLocation))
        panel.orderFrontRegardless()
        panel.invalidateShadow()
        guard dismissMonitor == nil else { return }
        // Global monitors see only events sent to other apps, so clicks inside the popup are kept.
        dismissMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .scrollWheel, .keyDown]
        ) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
    }

    func close() {
        panel.orderOut(nil)
        if let dismissMonitor {
            NSEvent.removeMonitor(dismissMonitor)
            self.dismissMonitor = nil
        }
    }

    private func origin(for size: NSSize, near pointer: NSPoint) -> NSPoint {
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let x = min(max(pointer.x - 40, visible.minX), visible.maxX - size.width)
        let below = pointer.y - 20 - size.height
        let y = below >= visible.minY ? below : min(pointer.y + 20, visible.maxY - size.height)
        return NSPoint(x: x, y: y)
    }
}

/// The popup is never the key window, so its buttons must accept the first click.
private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
