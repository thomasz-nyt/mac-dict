import AppKit

@MainActor
public enum ClipboardCapture {
    /// Runs `copy`, returns the text it put on the pasteboard, then restores what was there before.
    public static func text(
        from pasteboard: NSPasteboard = .general,
        timeout: Duration = .milliseconds(500),
        copy: () -> Void
    ) async -> String? {
        let saved = contents(of: pasteboard)
        let before = pasteboard.changeCount
        copy()

        let deadline = ContinuousClock.now + timeout
        while pasteboard.changeCount == before, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        guard pasteboard.changeCount != before else { return nil }

        let copied = pasteboard.string(forType: .string)
        restore(saved, to: pasteboard)
        return copied
    }

    private static func contents(of pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            var formats: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                formats[type] = item.data(forType: type)
            }
            return formats
        }
    }

    private static func restore(_ saved: [[NSPasteboard.PasteboardType: Data]], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let items = saved.map { formats in
            let item = NSPasteboardItem()
            for (type, data) in formats {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(items)
    }
}
