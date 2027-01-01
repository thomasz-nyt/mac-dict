import Foundation

public enum QueryNormalizer {
    private static let surroundingCharacters = CharacterSet.whitespacesAndNewlines
        .union(.punctuationCharacters)
        .subtracting(CharacterSet(charactersIn: "-'"))

    public static func normalize(_ rawValue: String) -> String? {
        let collapsed = rawValue
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: surroundingCharacters)

        guard !collapsed.isEmpty, collapsed.count <= 80 else {
            return nil
        }
        return collapsed
    }
}
