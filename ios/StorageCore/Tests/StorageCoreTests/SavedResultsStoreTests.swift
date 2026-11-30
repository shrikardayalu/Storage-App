import XCTest
@testable import StorageCore

/// The photo check's answer is saved, so an unchanged library shows it at once on the next launch.
final class SavedResultsStoreTests: XCTestCase {
    private var url: URL!

    override func setUp() {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("results-\(UUID().uuidString).plist")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
    }

    private let items = [
        makeItem(id: "a", bytes: 4_000_000),
        makeItem(id: "b", bytes: 3_000_000),
        makeItem(id: "s", category: .screenshot, bytes: 1_000_000, daysAgo: 90),
    ]

    private func results(for items: [MediaItem], build: String = "7", date: Date = referenceDate) -> SavedResults {
        let report = JunkReport(
            duplicates: [DuplicateGroup(items: [items[0], items[1]], isExact: true)],
            findings: [JunkFinding(item: items[2], reason: .oldScreenshot)]
        )
        return SavedResults(fingerprint: LibraryFingerprint.of(items), build: build, date: date,
                            report: report, liveKeepReasons: ["a": .people])
    }

    func testSavedAnswerComesBackForTheSameLibrary() {
        let store = SavedResultsStore(fileURL: url)
        let saved = results(for: items)
        store.save(saved)

        let loaded = store.load(for: items, build: "7", now: referenceDate.addingTimeInterval(60))
        XCTAssertEqual(loaded, saved)
        XCTAssertEqual(loaded?.report.duplicates.first?.id, saved.report.duplicates.first?.id)
        XCTAssertEqual(loaded?.report.suggestedBytes, saved.report.suggestedBytes)
    }

    func testOrderOfItemsDoesNotMatter() {
        XCTAssertEqual(LibraryFingerprint.of(items), LibraryFingerprint.of(items.reversed()))
    }

    func testAnyChangeToTheLibraryDropsTheAnswer() {
        let store = SavedResultsStore(fileURL: url)
        store.save(results(for: items))
        let now = referenceDate.addingTimeInterval(60)

        XCTAssertNil(store.load(for: Array(items.dropLast()), build: "7", now: now), "an item removed")
        XCTAssertNil(store.load(for: items + [makeItem(id: "c")], build: "7", now: now), "an item added")
        var resized = items
        resized[0].currentBytes = 1_000
        XCTAssertNil(store.load(for: resized, build: "7", now: now), "an item that changed size")
    }

    func testANewBuildOrAnOldAnswerIsWorkedOutAgain() {
        let store = SavedResultsStore(fileURL: url)
        store.save(results(for: items))

        XCTAssertNil(store.load(for: items, build: "8", now: referenceDate.addingTimeInterval(60)))
        XCTAssertNil(store.load(for: items, build: "7", now: referenceDate.addingTimeInterval(SavedResultsStore.maxAge + 1)))
        XCTAssertNil(store.load(for: items, build: "7", now: referenceDate.addingTimeInterval(-60)), "saved in the future")
    }

    func testNothingSavedOrClearedLoadsNothing() {
        let store = SavedResultsStore(fileURL: url)
        XCTAssertNil(store.load(for: items, build: "7"))
        store.save(results(for: items))
        store.clear()
        XCTAssertNil(store.load(for: items, build: "7", now: referenceDate))
        XCTAssertNil(SavedResultsStore.inMemory.load(for: items, build: "7"))
    }
}
