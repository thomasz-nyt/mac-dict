import MacDictCore
import SwiftUI

/// A glanceable summary. The search panel has the full entry.
struct WordPopupView: View {
    static let width: CGFloat = 360

    private static let meaningsShown = 2
    private static let englishDefinitionsShown = 2
    private static let chineseDefinitionsShown = 2

    let result: LookupResult?
    /// Shown instead when there is no word to look up.
    var problem = "Could not read a word here."
    let speak: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let result {
                header(result)
                if let english = result.english.first {
                    Divider()
                    if !isSameWord(english.headword, result.query) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(english.headword)
                                .font(.headline)
                            secondary(pronunciation(of: english) ?? "")
                        }
                    }
                    summary(english, limit: Self.englishDefinitionsShown)
                }
                if let chinese = result.chinese.first {
                    Divider()
                    summary(chinese, limit: Self.chineseDefinitionsShown)
                }
                if let plainText = result.plainText {
                    Text(plainText)
                        .lineLimit(8)
                }
                if result.isEmpty {
                    secondary("No dictionary entry was found.")
                }
            } else {
                secondary(problem)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
    }

    private func header(_ result: LookupResult) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(result.query)
                    .font(.title2.weight(.bold))
                    .lineLimit(2)
                Spacer(minLength: 0)
                if !result.isEmpty, let word = result.speakableWord {
                    Button {
                        speak(word)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.title3)
                            .padding(4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    .help("Say the word")
                }
            }
            // "running" must not show how "run" is said.
            if let entry = result.english.first ?? result.chinese.first,
               isSameWord(entry.headword, result.query),
               let pronunciation = pronunciation(of: entry) {
                secondary(pronunciation)
            }
        }
    }

    private func isSameWord(_ first: String, _ second: String) -> Bool {
        first.caseInsensitiveCompare(second) == .orderedSame
    }

    private func pronunciation(of entry: DictionaryEntry) -> String? {
        entry.pronunciation ?? entry.meanings.compactMap(\.pronunciation).first
    }

    private func summary(_ entry: DictionaryEntry, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(entry.meanings.prefix(Self.meaningsShown).enumerated()), id: \.offset) { _, meaning in
                VStack(alignment: .leading, spacing: 4) {
                    Text(meaning.partOfSpeech)
                        .font(.caption.weight(.semibold))
                        .italic()
                        .foregroundStyle(.secondary)
                    ForEach(Array(shownDefinitions(meaning, limit: limit).enumerated()), id: \.offset) { index, text in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(index + 1)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.tertiary)
                            Text(text)
                                .font(.callout)
                                .lineLimit(6)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private func shownDefinitions(_ meaning: DictionaryMeaning, limit: Int) -> [String] {
        Array(meaning.definitions.map(\.text).filter { !$0.isEmpty }.prefix(limit))
    }

    private func secondary(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}
