/// Decides whether a double-click can be sent to what is under the pointer without activating it.
public enum ClickSafety {
    public struct Element: Equatable, Sendable {
        public let role: String
        public let actions: [String]

        public init(role: String, actions: [String]) {
            self.role = role
            self.actions = actions
        }
    }

    // Rows stay allowed: some apps lay ordinary prose out in tables.
    private static let controlRoles: Set<String> = [
        "AXButton", "AXLink", "AXMenu", "AXMenuItem", "AXMenuBarItem", "AXMenuButton", "AXPopUpButton",
        "AXCheckBox", "AXRadioButton", "AXRadioGroup", "AXDisclosureTriangle", "AXComboBox"
    ]

    /// `chain` is the element under the pointer followed by its ancestors.
    public static func canDoubleClick(_ chain: [Element]) -> Bool {
        guard chain.first?.role == "AXStaticText" else { return false }
        return !chain.contains { controlRoles.contains($0.role) || $0.actions.contains("AXPress") }
    }
}
