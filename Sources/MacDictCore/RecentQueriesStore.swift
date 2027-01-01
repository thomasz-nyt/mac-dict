import Combine
import Foundation

@MainActor
public final class RecentQueriesStore: ObservableObject {
    @Published public private(set) var history: [String]
    @Published public private(set) var favorites: [String]

    private let defaults: UserDefaults
    private let historyKey = "history.v1"
    private let favoritesKey = "favorites.v1"
    private let maximumHistoryCount = 100

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        history = defaults.stringArray(forKey: historyKey) ?? []
        favorites = defaults.stringArray(forKey: favoritesKey) ?? []
    }

    public func record(_ rawQuery: String) {
        guard let query = QueryNormalizer.normalize(rawQuery) else { return }
        history.removeAll { $0.caseInsensitiveCompare(query) == .orderedSame }
        history.insert(query, at: 0)
        history = Array(history.prefix(maximumHistoryCount))
        defaults.set(history, forKey: historyKey)
    }

    public func toggleFavorite(_ rawQuery: String) {
        guard let query = QueryNormalizer.normalize(rawQuery) else { return }
        if let index = favorites.firstIndex(where: { $0.caseInsensitiveCompare(query) == .orderedSame }) {
            favorites.remove(at: index)
        } else {
            favorites.insert(query, at: 0)
        }
        defaults.set(favorites, forKey: favoritesKey)
    }

    public func isFavorite(_ query: String) -> Bool {
        favorites.contains { $0.caseInsensitiveCompare(query) == .orderedSame }
    }

    public func clearHistory() {
        history = []
        defaults.removeObject(forKey: historyKey)
    }
}
