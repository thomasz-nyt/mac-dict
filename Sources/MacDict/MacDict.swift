import AppKit
import ApplicationServices
import AVFoundation
import Carbon
import MacDictCore
import SwiftUI

final class HotKeyManager {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var eventHandler: EventHandlerRef?
    private static let signature: OSType = 0x4D444943 // MDIC

    private let id: UInt32
    private var reference: EventHotKeyRef?

    init(id: UInt32) {
        self.id = id
        Self.installHandlerIfNeeded()
    }

    deinit {
        unregister()
    }

    @discardableResult
    func register(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) -> Bool {
        unregister()
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr else { return false }
        Self.handlers[id] = handler
        return true
    }

    func unregister() {
        if let reference {
            UnregisterEventHotKey(reference)
            self.reference = nil
        }
        Self.handlers.removeValue(forKey: id)
    }

    private static func installHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr, hotKeyID.signature == HotKeyManager.signature else {
                return OSStatus(eventNotHandledErr)
            }
            guard let handler = HotKeyManager.handlers[hotKeyID.id] else {
                return OSStatus(eventNotHandledErr)
            }
            DispatchQueue.main.async(execute: handler)
            return noErr
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandler
        )
    }
}

struct SelectedTextReader {
    enum Outcome {
        case text(String)
        case permissionRequired
        case unavailable
    }

    func read() -> Outcome {
        guard AXIsProcessTrustedWithOptions(nil) else {
            return .permissionRequired
        }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedElementValue: AnyObject?
        let focusedError = AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElementValue
        )
        guard focusedError == .success, let focusedElementValue else {
            return .unavailable
        }

        guard CFGetTypeID(focusedElementValue) == AXUIElementGetTypeID() else {
            return .unavailable
        }
        let focusedElement = unsafeBitCast(focusedElementValue, to: AXUIElement.self)
        var selectedTextValue: AnyObject?
        let textError = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextAttribute as CFString,
            &selectedTextValue
        )
        guard textError == .success,
              let selectedText = selectedTextValue as? String,
              !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .unavailable
        }
        return .text(selectedText)
    }

    @discardableResult
    func requestPermission() -> Bool {
        let options: NSDictionary = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as NSString: true
        ]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}

@MainActor
final class SpeechService {
    private let synthesizer = AVSpeechSynthesizer()

    func speakEnglish(_ text: String) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice()
        let configuredRate = UserDefaults.standard.double(forKey: "speech.rate")
        utterance.rate = configuredRate == 0 ? 0.47 : Float(configuredRate)
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func preferredVoice() -> AVSpeechSynthesisVoice? {
        if let identifier = UserDefaults.standard.string(forKey: "speech.englishVoice"),
           let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            return voice
        }
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "en-US" }
            .max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "en-US")
    }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published private(set) var focusSearchRequest = 0

    let search: SearchModel
    let recentQueries: RecentQueriesStore
    let speech = SpeechService()
    let dictionaries = DictionaryLookup()

    private init() {
        let dictionaries = self.dictionaries
        let recentQueries = RecentQueriesStore()
        self.recentQueries = recentQueries
        self.search = SearchModel(
            lookup: { await dictionaries.result(for: $0) },
            completions: AppModel.completions,
            didFind: { recentQueries.record($0) }
        )
    }

    private static func completions(for prefix: String) -> [String] {
        let range = NSRange(location: 0, length: (prefix as NSString).length)
        let words = NSSpellChecker.shared.completions(
            forPartialWordRange: range,
            in: prefix,
            language: "en_US",
            inSpellDocumentWithTag: 0
        )
        return Array((words ?? []).prefix(8))
    }

    func focusSearch() {
        focusSearchRequest += 1
    }

    func prepareTypedSearch() {
        speech.stop()
        search.reset()
        focusSearch()
    }

    func stopSpeechAndCancelLookup() {
        search.cancel()
        speech.stop()
    }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let window: NSWindow

    init(model: AppModel) {
        self.model = model
        self.window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()

        window.delegate = self
        window.title = "MacDict"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        // Comes to whichever Space you are on when called, without staying on all of them.
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.minSize = NSSize(width: 480, height: 400)
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: SearchPanelView(model: model, search: model.search) { [weak self] in
                self?.close()
            }
        )
    }

    func show(focusSearch: Bool) {
        window.deminiaturize(nil)
        positionOnActiveScreen()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
        if focusSearch {
            model.focusSearch()
        }
    }

    func close() {
        model.stopSpeechAndCancelLookup()
        window.orderOut(nil)
    }

    func windowWillClose(_ notification: Notification) {
        model.stopSpeechAndCancelLookup()
    }

    private func positionOnActiveScreen() {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else {
            window.center()
            return
        }
        let origin = NSPoint(
            x: visibleFrame.midX - window.frame.width / 2,
            y: visibleFrame.maxY - window.frame.height - 56
        )
        window.setFrameOrigin(origin)
    }
}

struct SearchPanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var search: SearchModel
    let onClose: () -> Void

    @FocusState private var searchIsFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            content
        }
        .background(.regularMaterial)
        .onChange(of: search.query) { _, _ in
            search.queryDidChange()
        }
        .onChange(of: model.focusSearchRequest) { _, _ in
            searchIsFocused = true
        }
        .onExitCommand(perform: onClose)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Type an English or Chinese word", text: $search.query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($searchIsFocused)
                .onSubmit { search.submit(search.query) }
            if search.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
            Button("Look Up") {
                search.submit(search.query)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private var content: some View {
        if let result = search.result {
            ResultView(model: model, recentQueries: model.recentQueries, result: result)
                .id(result.query)
        } else if !search.suggestions.isEmpty {
            suggestionList
        } else if let error = search.errorMessage {
            ContentUnavailableView(
                "Lookup unavailable",
                systemImage: "exclamationmark.magnifyingglass",
                description: Text(error)
            )
        } else {
            emptyState
        }
    }

    private var suggestionList: some View {
        List(search.suggestions, id: \.self) { suggestion in
            Button {
                search.submit(suggestion)
            } label: {
                HStack {
                    Text(suggestion)
                    Spacer()
                    Image(systemName: "arrow.turn.down.left")
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .listStyle(.inset)
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "character.book.closed")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.secondary)
            VStack(spacing: 6) {
                Text("English ⇄ 中文")
                    .font(.title3.weight(.semibold))
                Text("Control–Option–D looks up selected text.\nControl–Option–Space opens this search box.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(30)
    }
}

struct ResultView: View {
    let model: AppModel
    @ObservedObject var recentQueries: RecentQueriesStore
    let result: LookupResult

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if !result.matchedPhrases.isEmpty {
                    phraseList(result.matchedPhrases)
                }
                ForEach(Array(result.english.enumerated()), id: \.offset) { _, entry in
                    entrySection(entry, title: "English", systemImage: "text.book.closed")
                }
                ForEach(Array(result.chinese.enumerated()), id: \.offset) { _, entry in
                    entrySection(entry, title: "中文", systemImage: "character.book.closed.zh")
                }
                if let plainText = result.plainText {
                    Text(plainText)
                        .textSelection(.enabled)
                }
                ForEach(result.unavailable, id: \.self) { dictionary in
                    Label(
                        "Download \(dictionary.displayName) in Dictionary → Settings.",
                        systemImage: "externaldrive.badge.plus"
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(result.query)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .textSelection(.enabled)
            if let word = result.speakableWord {
                Button {
                    model.speech.speakEnglish(word)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                }
                .buttonStyle(.borderless)
                .keyboardShortcut("1", modifiers: .command)
                .help("Say the word (⌘1)")
            }
            Spacer()
            let isFavorite = recentQueries.isFavorite(result.query)
            Button {
                recentQueries.toggleFavorite(result.query)
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
            }
            .buttonStyle(.borderless)
            .help(isFavorite ? "Remove from favorites" : "Add to favorites")
        }
    }

    private func entrySection(_ entry: DictionaryEntry, title: String, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                Text(entry.headword)
                    .font(.headline)
                if let pronunciation = entry.pronunciation {
                    Text(pronunciation)
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(Array(entry.meanings.enumerated()), id: \.offset) { _, meaning in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text(meaning.partOfSpeech.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                        if let pronunciation = meaning.pronunciation {
                            Text(pronunciation)
                                .font(.callout)
                        }
                    }
                    .foregroundStyle(.secondary)
                    definitionList(meaning.definitions)
                }
            }
            if !entry.phrases.isEmpty {
                DisclosureGroup("Phrases") {
                    phraseList(entry.phrases)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let origin = entry.origin {
                DisclosureGroup("Origin") {
                    Text(origin)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func phraseList(_ phrases: [DictionaryPhrase]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(phrases.enumerated()), id: \.offset) { _, phrase in
                Text(phrase.title)
                    .font(.body.weight(.semibold))
                definitionList(phrase.definitions)
            }
        }
    }

    private func definitionList(_ definitions: [DictionaryDefinition]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(definitions.enumerated()), id: \.offset) { _, definition in
                VStack(alignment: .leading, spacing: 6) {
                    if !definition.text.isEmpty {
                        Text(definition.text)
                            .lineSpacing(4)
                    }
                    ForEach(Array(definition.examples.enumerated()), id: \.offset) { _, example in
                        Text([example.text, example.translation].compactMap { $0 }.joined(separator: "  "))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.leading, definition.isSubsense ? 18 : 0)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel

    @AppStorage("speech.englishVoice") private var englishVoice = ""
    @AppStorage("speech.rate") private var speechRate = 0.47

    private var englishVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "en-US" }
            .sorted { lhs, rhs in
                if lhs.quality != rhs.quality { return lhs.quality.rawValue > rhs.quality.rawValue }
                return lhs.name < rhs.name
            }
    }

    var body: some View {
        Form {
            Section("Shortcuts") {
                LabeledContent("Selected text", value: "Control–Option–D")
                LabeledContent("Typed search", value: "Control–Option–Space")
            }

            Section("Speech") {
                Picker("English voice", selection: $englishVoice) {
                    Text("Best installed").tag("")
                    ForEach(englishVoices, id: \.identifier) { voice in
                        Text(voiceLabel(voice)).tag(voice.identifier)
                    }
                }
                HStack {
                    Text("Rate")
                    Slider(value: $speechRate, in: 0.32...0.60)
                    Text(speechRate.formatted(.number.precision(.fractionLength(2))))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Text("For natural speech, download a Premium voice in System Settings → Accessibility → Spoken Content.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy") {
                Text("Lookups never leave this Mac.")
                    .foregroundStyle(.secondary)
                Button("Clear History", role: .destructive) { model.recentQueries.clearHistory() }
            }
        }
        .formStyle(.grouped)
        .padding(10)
    }

    private func voiceLabel(_ voice: AVSpeechSynthesisVoice) -> String {
        switch voice.quality {
        case .premium: return "\(voice.name) · Premium"
        case .enhanced: return "\(voice.name) · Enhanced"
        default: return voice.name
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel.shared
    private let selectedTextReader = SelectedTextReader()
    private lazy var panelController = PanelController(model: model)
    private let selectedTextHotKey = HotKeyManager(id: 1)
    private let typedSearchHotKey = HotKeyManager(id: 2)
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private let pointedWordReader = PointedWordReader()
    private let selectionCopier = SelectionCopier()
    private var isLookingUpPointedWord = false
    private lazy var wordPopup = WordPopup()
    private lazy var tapMonitor = TrackpadTapMonitor { [weak self] in
        self?.lookUpPointedWord()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        setupMenuBar()
        registerHotKeys()
        startTapLookup()
        // Starts quietly in the menu bar, unless there is a warning that needs to be seen.
        if model.search.errorMessage != nil {
            panelController.show(focusSearch: true)
        }
    }

    /// Opening the app again while it runs brings up the search window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showTypedSearch()
        return false
    }

    private func startTapLookup() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(
            self,
            selector: #selector(applicationCameForward),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        // Trackpads stop reporting after sleep until they are started again.
        workspace.addObserver(self, selector: #selector(restartTapMonitor), name: NSWorkspace.didWakeNotification, object: nil)
        requestAccessibilityIfNeeded()

        guard tapMonitor.start() else {
            warn("No trackpad was found, so three-finger tap is off.")
            return
        }
        if systemLookUpUsesThreeFingerTap {
            warn("Turn off “Look up & data detectors” in System Settings → Trackpad, or both will answer a tap.")
        }
    }

    /// Keeps an earlier warning, such as a shortcut conflict, from being replaced.
    private func warn(_ message: String) {
        model.search.errorMessage = [model.search.errorMessage, message].compactMap { $0 }.joined(separator: "\n")
    }

    /// macOS lets only the user allow this, so show its prompt and carry on once they have.
    private func requestAccessibilityIfNeeded() {
        guard !AXIsProcessTrusted() else {
            requestTextPositionsFromFrontmost()
            return
        }
        selectedTextReader.requestPermission()
        Task { [weak self] in
            while !AXIsProcessTrusted() {
                try? await Task.sleep(for: .seconds(1))
            }
            self?.requestTextPositionsFromFrontmost()
        }
    }

    private func requestTextPositionsFromFrontmost() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication else { return }
        pointedWordReader.requestTextPositions(from: frontmost)
    }

    private var systemLookUpUsesThreeFingerTap: Bool {
        let value = CFPreferencesCopyAppValue(
            "TrackpadThreeFingerTapGesture" as CFString,
            "com.apple.AppleMultitouchTrackpad" as CFString
        )
        return (value as? Int ?? 0) != 0
    }

    @objc private func applicationCameForward(_ notification: Notification) {
        guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        pointedWordReader.requestTextPositions(from: application)
    }

    @objc private func restartTapMonitor() {
        tapMonitor.start()
        // A Bluetooth trackpad can reconnect a few seconds after the Mac wakes.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            self?.tapMonitor.start()
        }
    }

    private func lookUpPointedWord() {
        guard AXIsProcessTrusted() else {
            selectedTextReader.requestPermission()
            return
        }
        // A second tap must not overlap the first one's use of the clipboard.
        guard !isLookingUpPointedWord else { return }
        isLookingUpPointedWord = true
        // Closed first, because the popup would otherwise close on the simulated click.
        wordPopup.close()
        Task {
            defer { isLookingUpPointedWord = false }
            await lookUpWordUnderPointer()
        }
    }

    private func lookUpWordUnderPointer() async {
        let word: String?
        switch pointedWordReader.wordUnderPointer() {
        case .word(let found):
            word = found
        case .nothingThere:
            word = nil
        case .positionsUnavailable(let target):
            // A private clipboard, such as a copied password, is never touched.
            guard let target, !ClipboardCapture.isPrivate() else {
                show(nil, problem: "MacDict cannot safely read a word here. Copy it into typed search.")
                return
            }
            word = await selectionCopier.word(at: target.point, in: target.processID)
        case .selectionOnly(let processID):
            guard !ClipboardCapture.isPrivate() else {
                show(nil, problem: "The clipboard holds something private, so MacDict left it alone.")
                return
            }
            guard let selected = await selectionCopier.selection(in: processID) else {
                show(nil, problem: "Select a word here first, then tap.")
                return
            }
            word = selected
        }
        guard let word else {
            show(nil)
            return
        }
        let result = await model.dictionaries.result(for: word)
        if !result.isEmpty, result.speakableWord != nil {
            model.recentQueries.record(result.query)
        }
        show(result)
    }

    private func show(_ result: LookupResult?, problem: String? = nil) {
        var view = WordPopupView(result: result) { [weak self] word in
            self?.model.speech.speakEnglish(word)
        }
        if let problem { view.problem = problem }
        wordPopup.show(view)
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "book.closed.fill",
            accessibilityDescription: "MacDict"
        )

        let menu = NSMenu()
        let selectedItem = NSMenuItem(
            title: "Look Up Selected Text",
            action: #selector(lookUpSelectedText),
            keyEquivalent: ""
        )
        selectedItem.target = self
        menu.addItem(selectedItem)

        let searchItem = NSMenuItem(
            title: "Type a Word…",
            action: #selector(showTypedSearch),
            keyEquivalent: ""
        )
        searchItem.target = self
        menu.addItem(searchItem)
        menu.addItem(.separator())

        let permissionItem = NSMenuItem(
            title: "Grant Accessibility Access…",
            action: #selector(grantAccessibilityAccess),
            keyEquivalent: ""
        )
        permissionItem.target = self
        menu.addItem(permissionItem)

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit MacDict",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    private func registerHotKeys() {
        let lookupSucceeded = selectedTextHotKey.register(
            keyCode: UInt32(kVK_ANSI_D),
            modifiers: UInt32(controlKey | optionKey)
        ) { [weak self] in
            self?.lookUpSelectedText()
        }
        let searchSucceeded = typedSearchHotKey.register(
            keyCode: UInt32(kVK_Space),
            modifiers: UInt32(controlKey | optionKey)
        ) { [weak self] in
            self?.showTypedSearch()
        }
        if !lookupSucceeded || !searchSucceeded {
            showTypedSearch()
            model.search.errorMessage = "A global shortcut is already in use. MacDict remains available from the menu bar."
        }
    }

    @objc private func lookUpSelectedText() {
        switch selectedTextReader.read() {
        case .text(let text):
            panelController.show(focusSearch: false)
            model.search.submit(text)
        case .permissionRequired:
            model.prepareTypedSearch()
            panelController.show(focusSearch: true)
            model.search.errorMessage = "Accessibility permission is required to read selected text. Typed search still works."
        case .unavailable:
            model.prepareTypedSearch()
            panelController.show(focusSearch: true)
            model.search.errorMessage = "This app did not expose its selected text. Type or paste the word instead."
        }
    }

    @objc private func showTypedSearch() {
        model.prepareTypedSearch()
        panelController.show(focusSearch: true)
    }

    @objc private func grantAccessibilityAccess() {
        if !selectedTextReader.requestPermission() {
            selectedTextReader.openAccessibilitySettings()
        }
    }

    @objc private func openSettings() {
        let window = settingsWindow ?? makeSettingsWindow()
        settingsWindow = window
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeSettingsWindow() -> NSWindow {
        let view = SettingsView(model: model).frame(width: 520, height: 430)
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "MacDict Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

@main
@MainActor
struct MacDictApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model = AppModel.shared

    var body: some Scene {
        Settings {
            SettingsView(model: model)
                .frame(width: 520, height: 430)
        }
    }
}
