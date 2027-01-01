import XCTest
@testable import MacDictCore

final class RecentQueriesStoreTests: XCTestCase {
    @MainActor
    func testHistoryDeduplicatesCaseInsensitivelyAndFavoritesToggle() {
        let suite = "RecentQueriesStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = RecentQueriesStore(defaults: defaults)

        store.record("Hello")
        store.record("world")
        store.record("hello")
        XCTAssertEqual(store.history, ["hello", "world"])

        store.toggleFavorite("hello")
        XCTAssertTrue(store.isFavorite("HELLO"))
        store.toggleFavorite("Hello")
        XCTAssertFalse(store.isFavorite("hello"))

        store.clearHistory()
        XCTAssertTrue(store.history.isEmpty)
    }
}
