import Combine
import Foundation

@MainActor
public final class SearchModel: ObservableObject {
    @Published public var query = ""
    @Published public private(set) var result: LookupResult?
    @Published public private(set) var suggestions: [String] = []
    @Published public private(set) var isLoading = false
    @Published public var errorMessage: String?

    private let lookup: @Sendable (String) async -> LookupResult
    private let completions: (String) -> [String]
    private let didFind: (String) -> Void
    private var submittedQuery: String?
    private var requestID = UUID()

    public init(
        lookup: @escaping @Sendable (String) async -> LookupResult,
        completions: @escaping (String) -> [String],
        didFind: @escaping (String) -> Void
    ) {
        self.lookup = lookup
        self.completions = completions
        self.didFind = didFind
    }

    @discardableResult
    public func submit(_ rawQuery: String) -> Task<Void, Never>? {
        guard let normalized = QueryNormalizer.normalize(rawQuery) else {
            cancel()
            // Marks the current text as handled, so suggestions do not cover the message.
            submittedQuery = query
            result = nil
            suggestions = []
            errorMessage = "Enter a word or short phrase."
            return nil
        }
        cancel()
        submittedQuery = normalized
        query = normalized
        result = nil
        suggestions = []
        errorMessage = nil
        isLoading = true

        let id = requestID
        return Task {
            let found = await lookup(normalized)
            guard id == requestID else { return }
            isLoading = false
            guard !found.isEmpty else {
                let downloads = found.unavailable.map { " Download \($0.displayName) in Dictionary → Settings." }
                errorMessage = "No dictionary entry was found for “\(normalized)”." + downloads.joined()
                return
            }
            result = found
            didFind(normalized)
        }
    }

    /// Called for every change to `query`, including the ones this model makes itself.
    public func queryDidChange() {
        guard query != submittedQuery else { return }
        if submittedQuery != nil {
            cancel()
            submittedQuery = nil
            result = nil
            errorMessage = nil
        }
        suggestions = query.count >= 2 ? completions(query) : []
    }

    public func reset() {
        cancel()
        submittedQuery = nil
        query = ""
        result = nil
        suggestions = []
        errorMessage = nil
    }

    public func cancel() {
        requestID = UUID()
        isLoading = false
    }
}
