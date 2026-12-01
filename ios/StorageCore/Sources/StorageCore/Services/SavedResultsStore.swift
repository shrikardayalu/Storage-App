import Foundation

/// The photo check's finished answer for one library: what the junk finder
/// suggests and why each Live Photo is better left Live. Saved so the next
/// launch can show the same numbers at once, instead of reading every saved
/// measurement and comparing the whole library again to arrive at them.
public struct SavedResults: Codable, Sendable, Equatable {
    /// Which library this answer is for. See `LibraryFingerprint`.
    public let fingerprint: UInt64
    /// The app build that worked it out: a new build may judge photos differently.
    public let build: String
    public let date: Date
    public let report: JunkReport
    public let liveKeepReasons: [MediaItem.ID: KeepReason]

    public init(fingerprint: UInt64, build: String, date: Date, report: JunkReport, liveKeepReasons: [MediaItem.ID: KeepReason]) {
        self.fingerprint = fingerprint
        self.build = build
        self.date = date
        self.report = report
        self.liveKeepReasons = liveKeepReasons
    }
}

/// Keeps the latest `SavedResults` between launches. It's a cache: losing it
/// only means working the answer out again, and nothing in it leaves the phone.
/// Changes never trust it; they check every item in Photos first.
public struct SavedResultsStore: Sendable {
    /// Where the answer is kept; nil keeps nothing (tests and previews).
    public let fileURL: URL?

    /// How long a saved answer is used for. Old screenshots are judged by age,
    /// so an answer this old is worked out again even if no photo changed.
    public static let maxAge: TimeInterval = 7 * 86_400

    public init(fileURL: URL?) {
        self.fileURL = fileURL
    }

    public static let inMemory = SavedResultsStore(fileURL: nil)

    /// The saved answer, if it's for exactly this library, from this build, and recent.
    public func load(for items: [MediaItem], build: String, now: Date = Date()) -> SavedResults? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL),
              let saved = try? PropertyListDecoder().decode(SavedResults.self, from: data) else { return nil }
        let age = now.timeIntervalSince(saved.date)
        guard saved.build == build, age >= 0, age < Self.maxAge,
              saved.fingerprint == LibraryFingerprint.of(items) else { return nil }
        return saved
    }

    public func save(_ results: SavedResults) {
        guard let fileURL else { return }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(results) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }

    /// Forgets the saved answer, so the next launch works it out again.
    /// Empties the file instead of removing it: only the video exporter and the
    /// picked-folder cleanup may remove files (see Tools/check-no-device-access.sh),
    /// and an empty file simply fails to load.
    public func clear() {
        guard let fileURL else { return }
        try? Data().write(to: fileURL, options: .atomic)
    }
}

/// A number that changes whenever anything the photo check looks at changes:
/// an item added or removed, or one whose size, kind, date or traits differ.
/// The order of the items doesn't matter. Stable across launches.
public enum LibraryFingerprint {
    public static func of(_ items: [MediaItem]) -> UInt64 {
        var total = UInt64(truncatingIfNeeded: items.count)
        for item in items {
            // Summed, so the order the items come in doesn't change the answer.
            total &+= hash(item)
        }
        return total
    }

    static func hash(_ item: MediaItem) -> UInt64 {
        var hasher = FNV()
        hasher.add(item.id)
        hasher.add(item.category.rawValue)
        hasher.add(item.format.rawValue)
        hasher.add(item.creationDate.timeIntervalSinceReferenceDate.bitPattern)
        hasher.add(UInt64(bitPattern: Int64(item.pixelWidth)))
        hasher.add(UInt64(bitPattern: Int64(item.pixelHeight)))
        hasher.add(UInt64(bitPattern: item.originalBytes))
        hasher.add(UInt64(bitPattern: item.currentBytes))
        hasher.add(UInt64(bitPattern: item.livePhotoVideoBytes))
        hasher.add(UInt64(bitPattern: Int64(item.traits.rawValue)))
        hasher.add(item.burstID ?? "")
        hasher.add(item.compressionLevel?.rawValue ?? "")
        return hasher.value
    }

    /// 64-bit FNV-1a: Swift's own `Hasher` is seeded differently on every launch.
    private struct FNV {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325

        mutating func add(_ byte: UInt8) {
            value = (value ^ UInt64(byte)) &* 0x100_0000_01b3
        }

        mutating func add(_ number: UInt64) {
            for shift in stride(from: 0, to: 64, by: 8) { add(UInt8(truncatingIfNeeded: number >> UInt64(shift))) }
        }

        mutating func add(_ text: String) {
            for byte in text.utf8 { add(byte) }
            // Ends each string, so "ab" + "c" and "a" + "bc" differ.
            add(UInt8(0xff))
        }
    }
}
