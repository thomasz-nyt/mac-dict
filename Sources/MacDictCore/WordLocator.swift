import CoreGraphics
import Foundation

public enum WordLocator {
    public enum Outcome: Equatable {
        case word(String)
        case nothingThere
        /// The app reports no usable positions, so another method is needed.
        case positionsUnavailable
    }

    private static let maximumWords = 2000

    /// Finds the word drawn under `point`, asking `bounds` where each word is.
    public static func word(in text: String, at point: CGPoint, bounds: (NSRange) -> CGRect?) -> Outcome {
        let found = words(in: text).prefix(maximumWords)
        // Some apps answer with the whole paragraph's frame for any range, which would always
        // match the first word.
        if found.count > 1, let first = found.first, let last = found.last,
           let frame = bounds(first.range), !frame.isEmpty, frame == bounds(last.range) {
            return .positionsUnavailable
        }
        var measured = false
        for (word, range) in found {
            guard let frame = bounds(range), !frame.isEmpty else { continue }
            measured = true
            if frame.contains(point) { return .word(word) }
        }
        return measured ? .nothingThere : .positionsUnavailable
    }

    public static func word(in text: String, atCharacter index: Int) -> String? {
        words(in: text).first { NSLocationInRange(index, $0.range) }?.word
    }

    private static func words(in text: String) -> [(word: String, range: NSRange)] {
        var found: [(String, NSRange)] = []
        let whole = NSRange(location: 0, length: (text as NSString).length)
        (text as NSString).enumerateSubstrings(in: whole, options: .byWords) { substring, range, _, _ in
            if let substring { found.append((substring, range)) }
        }
        return found
    }
}
