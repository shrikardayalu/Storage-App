import Foundation
import Observation
import StorageCore

enum AppTab: Hashable {
    case home
    case library
    case settings
}

/// What the Recently Deleted guide is following up on.
struct CleanupGuide: Identifiable, Equatable {
    enum Kind: Equatable {
        case deleted(DeletionReceipt)
        case convertedLivePhotos([StillConversion])
        case keptBurstPicks(BurstReceipt)
        case shrunkVideo(VideoReplacement)
        /// "Shrink all at once": the videos swapped, and how many were left alone
        /// because their copy wouldn't have been smaller.
        case shrunkVideos([VideoReplacement], skipped: Int)
        /// One-tap Photo Cleanup: what was removed, and the Live Photos made into stills.
        case photoCleanup(DeletionReceipt?, [StillConversion])
        /// PNG screenshots replaced by smaller HEIC copies; the PNGs are in Recently Deleted.
        case resavedScreenshots(ScreenshotResaveReceipt)
    }

    let id = UUID()
    let kind: Kind
    /// IDs of what went to Recently Deleted, for the "look for these" thumbnails.
    let removedIDs: [MediaItem.ID]
    /// Space that should come back once Recently Deleted is emptied.
    let expectedBytes: Int64

    var count: Int { removedIDs.count }

    /// What the results screen calls this cleanup.
    var resultTitle: String {
        switch kind {
        case .deleted: count == 1 ? L("Deleted 1 item") : L("Deleted \(count) items")
        case .convertedLivePhotos: count == 1 ? L("1 Live Photo \u{2192} still") : L("\(count) Live Photos \u{2192} stills")
        case .keptBurstPicks(let receipt): receipt.keepers.count == 1 ? L("Best shot of 1 burst") : L("Best shot of \(receipt.keepers.count) bursts")
        case .shrunkVideo(let result): result.wasTrimmed ? L("Trimmed and shrank a video") : L("Shrank a video")
        case .shrunkVideos: count == 1 ? L("Shrank 1 video") : L("Shrank \(count) videos")
        case .photoCleanup: count == 1 ? L("Photo Cleanup: 1 photo") : L("Photo Cleanup: \(count) photos")
        case .resavedScreenshots: count == 1 ? L("Re-saved 1 screenshot") : L("Re-saved \(count) screenshots")
        }
    }

    var resultSource: FreedSource {
        switch kind {
        case .shrunkVideo, .shrunkVideos: return .videos
        default: return .photos
        }
    }
}

/// The steps of a photo check, in order.
enum AnalysisStage: Equatable {
    /// Nothing is running.
    case idle
    /// Reading saved measurements and working out which photos are new.
    case preparing
    /// Looking at photos one by one. The only step with a count.
    case measuring
    /// Comparing what was measured, to find the duplicates and junk.
    case comparing
}

/// One tap of the guide's Measure Again: when it finished, and how much more
/// free space came back during it.
struct ReclaimCheck: Equatable {
    let date: Date
    let gainedBytes: Int64
}

/// Shared app state: real device storage readings, the photo library scan,
/// selection, changes, and navigation. Views read from it and call its methods;
/// all device access goes through the injected services, so tests and previews
/// swap in mocks. The only changes go through `PhotoChangeService`, which
/// changes only the items the person approved on a review screen.
@MainActor
@Observable
final class AppModel {
    // MARK: Device storage

    /// The most recent reading of the phone's storage.
    private(set) var deviceStorage: StorageSnapshot?
    /// Saved readings, oldest first. At most one per minute.
    private(set) var storageHistory = StorageHistory()
    private(set) var storageReadFailed = false

    // MARK: Storage health + restart coach

    /// Why Home suggests a look at storage, if it does.
    var storageWarning: StorageWarning? {
        StorageWarning.evaluate(latest: deviceStorage, history: storageHistory)
    }

    /// Takes a fresh reading as the baseline, so the next open after a
    /// restart can show what came back.
    func startRestart() async {
        await refreshDeviceStorage()
        guard let baseline = deviceStorage else { return }
        restartCoach = RestartCoachState(pending: PendingRestart(baseline: baseline), result: nil)
        saveRestartCoach()
    }

    func cancelRestart() {
        restartCoach.pending = nil
        saveRestartCoach()
    }

    func dismissRestartResult() {
        restartCoach.result = nil
        saveRestartCoach()
    }

    /// On every reading: if the phone started up since the baseline, measure
    /// what came back and add it to the results. A suggestion nobody acted on
    /// is dropped after a few days.
    private func checkForRestart(_ snapshot: StorageSnapshot) {
        guard let pending = restartCoach.pending else { return }
        if pending.restarted(now: snapshot.date, uptime: uptime()) {
            let result = RestartResult(date: snapshot.date, gainedBytes: pending.gained(now: snapshot))
            if result.gaveSpaceBack {
                let id = freed.open(.restart, title: L("Restarted your iPhone"), baseline: pending.baseline)
                freed.record(snapshot)
                freed.close(id)
            }
            restartCoach = RestartCoachState(pending: nil, result: result)
            saveRestartCoach()
        } else if pending.isExpired(now: snapshot.date) {
            cancelRestart()
        }
    }

    private func saveRestartCoach() {
        try? restartStore.save(restartCoach)
    }

    // MARK: Library scan

    /// The latest read-only scan of the photo library, if one has run.
    private(set) var libraryScan: LibraryScan?
    /// What each tool works on, sorted and totalled once per scan. Screens read
    /// these many times per redraw, so they must never be worked out on the spot:
    /// with a whole library that froze the app.
    private var lists = LibraryLists()
    private(set) var photoAccess: PhotoAccess = .notDetermined
    private(set) var isScanning = false
    /// Why the last scan didn't finish, shown on the scan card.
    private(set) var scanError: PhotoScanError?
    /// When the library was last re-read on coming back to the app.
    private var lastReturnScan = Date.distantPast
    var errorMessage: String?

    // MARK: Cleanup

    /// Items picked in the Library. Only IDs from the latest scan can be in it.
    private(set) var selection = MediaSelection()
    var isSelecting = false
    /// True while a delete or conversion is running.
    private(set) var isChanging = false
    /// The review sheet is open.
    var isReviewing = false
    /// Shown full screen after a cleanup, until the person closes it.
    var guide: CleanupGuide?
    /// The latest cleanup's guide, so it can be opened again from Home.
    private(set) var lastGuide: CleanupGuide?
    /// Waits for the review sheet to close before the guide opens.
    private var pendingGuide: CleanupGuide?
    /// Free space before the last cleanup, and since.
    private(set) var reclaim: ReclaimMeasurement?
    /// The person closed Home's reminder about the latest cleanup's space.
    private var waitingDismissed = false
    /// True while the guide is re-reading free space.
    private(set) var isCheckingReclaim = false
    /// The guide's latest check, so it can say whether anything changed.
    private(set) var lastReclaimCheck: ReclaimCheck?

    // MARK: Duplicates + junk (Build Plan step 7)

    /// Measurements per photo, kept across scans and launches so only new photos are measured again.
    private var photoSignals: [MediaItem.ID: PhotoSignals] = [:]
    /// Reading the saved measurements from disk, started at most once. Callers
    /// wait on it, so two that ask at once both see every measurement.
    private var savedSignalsLoad: Task<Void, Never>?
    /// The last finished photo check, so a launch with an unchanged library
    /// shows its numbers at once instead of working them out all over again.
    private let resultsStore: SavedResultsStore
    /// The measuring that's running, if any. The model owns it, so it carries
    /// on when the screen that asked for it goes away.
    private var junkTask: Task<Void, Never>?
    /// True once every photo in the latest scan has been through the junk finder this session.
    private(set) var junkAnalysisFinished = false
    /// True once every Live Photo in this scan has been checked. The rest of the
    /// library can still be measuring; a Live Photo only depends on its own signals.
    private(set) var liveCheckFinished = false
    /// Share of Live Photos checked so far, 0 to 1. Separate from `analysisProgress`,
    /// which covers every photo the junk finder still has to look at.
    private(set) var liveAnalysisProgress: Double = 0
    /// Photos that were tried since the app opened and that Photos couldn't hand
    /// over. They count as looked at, and aren't tried again until the next launch.
    private var unmeasurable: Set<MediaItem.ID> = []
    /// Counts the photo checks started, so progress from one that was stopped is ignored.
    private var analysisRun = 0
    /// Counts the interim reports started, so one that was abandoned doesn't clear its successor.
    private var reportToken = 0
    /// Bumped each time a junk report starts, so a slow older pass can't overwrite a newer one.
    private var reportGeneration = 0
    /// The report being built in the background, if any. Measuring doesn't wait for it.
    private var reportTask: Task<Void, Never>?
    /// How many photos are measured between saves and progress steps.
    static let analysisBatch = 100
    /// Seconds between interim junk reports while photos are still being measured.
    static let reportInterval: TimeInterval = 8
    /// What the junk finder suggests; nil until the photos have been measured once.
    private(set) var junkReport: JunkReport?
    /// One-tap Photo Cleanup for the scanned library, once the photos have been checked.
    private(set) var photoCleanupPlan: PhotoCleanupPlan?
    /// Why each Live Photo is better left Live (people, pets, scenery, a
    /// favorite, not checked yet). Nil until the photos have been checked once.
    private(set) var liveKeepReasons: [MediaItem.ID: KeepReason]?
    /// The Live Photos a still would do for. Nil until the photos have been checked once.
    private(set) var suggestedLivePhotos: [MediaItem]?
    /// Every junk suggestion as a swipe card, including ones already kept on a swipe.
    private var allSwipeCandidates: [SwipeCandidate]?
    /// The swipe feed: every junk suggestion except photos already kept on a swipe.
    private(set) var swipeCandidates: [SwipeCandidate]?
    // Totals of the three above, added up when they change. Home asks for
    // them many times per redraw, and adding up a whole report each time
    // made scrolling stutter while photos were still being checked.
    private(set) var junkSaving: Int64?
    private(set) var swipeSaving: Int64?
    private var suggestedLiveSaving: Int64 = 0
    private(set) var isAnalyzing = false
    /// Share of the library's photos measured so far, 0 to 1. Photos measured
    /// on an earlier run count, so a run that picks up where one stopped
    /// starts from there instead of from nothing.
    private(set) var analysisProgress: Double = 0
    /// What the photo check is doing right now, so a loader can say so instead
    /// of showing a bar stuck at 0% or 100% while something else is going on.
    private(set) var analysisStage: AnalysisStage = .idle
    /// Photos measured so far, and how many there are to measure.
    private(set) var analysisDone = 0
    private(set) var analysisTotal = 0
    /// Set when the library changed under a running check: it stops at the
    /// next photo and starts again on the new library.
    private var restartAnalysis = false
    /// How long the last junk report took to work out. Interim reports are
    /// spaced out by it, so a big library doesn't spend its time comparing.
    private var lastReportDuration: TimeInterval = 0
    /// Photos swiped right (kept) in Swipe to clean. They don't come back in
    /// the swipe feed, or count toward its saving, once a swipe session is done.
    private(set) var swipeKept: Set<MediaItem.ID> = []
    private let swipeKeptDefaults: UserDefaults?
    static let swipeKeptKey = "swipe.kept"

    /// Remembers photos kept in Swipe to clean so they aren't offered again.
    func markSwipeKept(_ ids: some Sequence<MediaItem.ID>) {
        let before = swipeKept.count
        swipeKept.formUnion(ids)
        guard swipeKept.count != before else { return }
        swipeKeptDefaults?.set(Array(swipeKept), forKey: Self.swipeKeptKey)
        publishSwipeFeed()
    }

    /// The swipe feed and what it could free, from every suggestion minus the kept ones.
    private func publishSwipeFeed() {
        let feed = allSwipeCandidates?.filter { !swipeKept.contains($0.id) }
        swipeCandidates = feed
        swipeSaving = feed.map { $0.reduce(Int64(0)) { $0 + $1.item.currentBytes } }
    }

    // MARK: Files cleanup (Build Plan step 8)

    /// The one folder the person picked in Files. The app reads and deletes nothing outside it.
    private(set) var pickedFolder: URL?
    private(set) var folderScan: FolderScan?
    private(set) var fileReport: FileReport?
    private(set) var isScanningFolder = false
    private(set) var folderError: FileChangeError?
    /// The latest file deletion, with free space measured before and after.
    private(set) var lastFileDeletion: FileDeletionReceipt?
    private(set) var fileReclaim: ReclaimMeasurement?

    // MARK: Guides for other apps (Build Plan step 10)

    /// The other-app guide on screen, if any.
    var otherAppGuide: OtherAppGuide?
    /// The open guide's entry in `freed`, once its starting reading is taken.
    private(set) var guideEntry: FreedEntry.ID?
    /// True while a guide is re-reading free space.
    private(set) var isCheckingGuide = false

    // MARK: Results (Build Plan step 11)

    /// What every action gave back, measured against free space.
    private(set) var freed = FreedLedger()
    var isShowingResults = false
    /// Sample numbers for screenshots are never saved over the real results.
    private var showingSampleResults = false

    // MARK: Storage health + restart coach (Build Plan step 9)

    /// A restart the person is about to do, and what the last one gave back.
    private(set) var restartCoach = RestartCoachState()
    /// The restart guide is on screen.
    var isShowingRestartGuide = false

    // MARK: Navigation

    var selectedTab: AppTab = .home
    /// Library tab filter; nil shows everything.
    var libraryGroup: ScanGroup?

    // MARK: Dependencies

    private let storageService: any DeviceStorageService
    private let historyStore: StorageHistoryStore
    private let freedStore: FreedLedgerStore
    private let photoScanner: any PhotoScanService
    private let photoChanges: any PhotoChangeService
    private let photoAnalyzer: any PhotoAnalysisService
    private let signalsStore: PhotoSignalsStore
    private let folderFiles: any FolderFilesService
    private let restartStore: RestartCoachStore
    /// Time since the phone started, including time asleep.
    private let uptime: @Sendable () -> TimeInterval

    init(
        storage: any DeviceStorageService = MockDeviceStorageService(),
        historyStore: StorageHistoryStore = .inMemory,
        freedStore: FreedLedgerStore = .inMemory,
        photoScanner: any PhotoScanService = MockPhotoScanService(items: []),
        photoChanges: any PhotoChangeService = MockPhotoLibrary(items: []),
        photoAnalyzer: any PhotoAnalysisService = MockPhotoAnalysis(),
        signalsStore: PhotoSignalsStore = .inMemory,
        resultsStore: SavedResultsStore = .inMemory,
        folderFiles: any FolderFilesService = MockFolderFiles(files: []),
        restartStore: RestartCoachStore = .inMemory,
        swipeKeptDefaults: UserDefaults? = nil,
        uptime: @escaping @Sendable () -> TimeInterval = { 1_000_000_000 }
    ) {
        self.storageService = storage
        self.swipeKeptDefaults = swipeKeptDefaults
        self.swipeKept = Set(swipeKeptDefaults?.stringArray(forKey: Self.swipeKeptKey) ?? [])
        self.restartStore = restartStore
        self.uptime = uptime
        self.historyStore = historyStore
        self.freedStore = freedStore
        self.photoScanner = photoScanner
        self.photoChanges = photoChanges
        self.photoAnalyzer = photoAnalyzer
        self.signalsStore = signalsStore
        self.resultsStore = resultsStore
        self.folderFiles = folderFiles
        self.storageHistory = historyStore.load()
        self.deviceStorage = storageHistory.latest
        self.freed = freedStore.load()
        self.restartCoach = restartStore.load()
    }

    /// One mock library that both scans and changes, for tests and previews.
    convenience init(
        storage: any DeviceStorageService = MockDeviceStorageService(),
        library: MockPhotoLibrary,
        analysis: MockPhotoAnalysis = MockPhotoAnalysis(),
        folder: MockFolderFiles = MockFolderFiles(files: [])
    ) {
        self.init(storage: storage, photoScanner: library, photoChanges: library, photoAnalyzer: analysis, folderFiles: folder)
    }

    /// The real configuration: volume readings saved in Application Support,
    /// a PhotoKit scanner of the whole library, and PhotoKit changes that
    /// touch only what the person approves.
    static func live() -> AppModel {
        // Smaller video copies from an earlier run that were never used.
        VideoExporter.removeLeftovers()
        return AppModel(
            storage: VolumeStorageService(),
            historyStore: .applicationSupport,
            freedStore: .applicationSupport,
            photoScanner: PhotoKitScanService(),
            photoChanges: PhotoKitChanges(),
            photoAnalyzer: PhotoKitAnalyzer(),
            // A cache: iOS may clear it when space is short, and it's measured again.
            signalsStore: PhotoSignalsStore(fileURL: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("photo-signals.bin")),
            resultsStore: SavedResultsStore(fileURL: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("photo-results.plist")),
            folderFiles: PickedFolderFiles(),
            restartStore: .applicationSupport,
            swipeKeptDefaults: .standard,
            uptime: { SystemUptime.sinceStart() }
        )
    }

    // MARK: Device storage

    /// Reads the phone's storage and saves the reading. Called on launch and
    /// whenever the app comes back to the foreground. The card always shows the
    /// fresh reading; history skips it if the last one is under a minute old.
    func refreshDeviceStorage() async {
        do {
            let snapshot = try await storageService.currentSnapshot()
            deviceStorage = snapshot
            storageReadFailed = false
            reclaim?.record(snapshot)
            // A restart's gain is its own entry: check first, then share the
            // reading with everything else. The other way round counted the
            // same free space twice (once on an open photo entry, once on the restart).
            checkForRestart(snapshot)
            freed.record(snapshot)
            saveFreed()
            if storageHistory.append(snapshot) {
                try? historyStore.save(storageHistory)
            }
        } catch {
            storageReadFailed = deviceStorage == nil
        }
    }

    // MARK: Library scan

    /// Reads the current Photos permission without prompting.
    func refreshPhotoAccess() async {
        photoAccess = await photoScanner.access()
    }

    /// Scans again on launch if Photos access was already given, so the
    /// Library is filled without a tap. Never shows the permission prompt.
    func scanIfAllowed() async {
        await refreshPhotoAccess()
        guard photoAccess.canRead, libraryScan == nil else { return }
        // Show what the last launch found straight away, then check it against
        // the library. Changes never rely on it: each one looks its items up fresh.
        if let items = await photoScanner.lastScan(), !items.isEmpty, libraryScan == nil, !isScanning {
            let store = resultsStore
            let build = Self.buildStamp
            let (scan, lists, saved) = await Task.detached(priority: .userInitiated) {
                let (scan, lists) = Self.organize(items)
                return (scan, lists, store.load(for: items, build: build))
            }.value
            if libraryScan == nil {
                libraryScan = scan
                self.lists = lists
                // The last check's answer for exactly this library: the same
                // numbers it would work out again, shown now. If Photos turns out
                // to have changed, the scan below works out new ones.
                if let saved { adopt(saved) }
            }
        }
        await scanLibrary()
    }

    /// Sorts and totals a scan's items. Slow on a big library, so call it off the main thread.
    private nonisolated static func organize(_ items: [MediaItem]) -> (LibraryScan, LibraryLists) {
        let scan = LibraryScan(items: items)
        return (scan, LibraryLists(scan))
    }

    /// Scans the photo library, asking for Photos access first if needed. With
    /// limited access it sees only the photos the person picked.
    /// Read-only: nothing in Photos changes.
    func scanLibrary() async {
        // A scan already running may have read the library before a change
        // this caller just made. Ask it to read once more when it's done,
        // instead of leaving deleted photos on screen until the next launch.
        guard !isScanning else { scanAgain = true; return }
        isScanning = true
        defer { isScanning = false }
        repeat {
            scanAgain = false
            await scanOnce()
        } while scanAgain
    }

    /// Set when a scan is asked for while one is running.
    private var scanAgain = false

    private func scanOnce() async {
        photoAccess = await photoScanner.access()
        if photoAccess == .notDetermined {
            photoAccess = await photoScanner.requestAccess()
        }
        do {
            let items = try await photoScanner.scanLibrary()
            // Sorting and totalling a big library is kept off the main thread.
            let previous = libraryScan?.items
            let organized = await Task.detached(priority: .userInitiated) { () -> (LibraryScan, LibraryLists)? in
                let (scan, lists) = Self.organize(items)
                // Nothing changed since the last scan: keep it, so no screen has to start over.
                return scan.items == previous ? nil : (scan, lists)
            }.value
            scanError = nil
            guard let (scan, lists) = organized else { return }
            libraryScan = scan
            self.lists = lists
            selection.prune(keeping: lists.ids)
            // A new library needs measuring again. The report below uses whatever
            // is already known, so the savings figures don't wait for that.
            junkAnalysisFinished = false
            if junkReport != nil {
                // An answer from the last launch: the measurements it came from
                // are needed before it can be worked out again.
                await loadSavedSignals()
                await updateJunkReport()
            } else {
                // A report still being worked out is for the library as it was.
                reportGeneration += 1
            }
            if let running = junkTask {
                // A check of the previous library is still going. It stops at
                // its next photo and starts again on this one. Waiting here for
                // it to get through the whole library kept "Removing…" on
                // screen for minutes after a cleanup made during the first check.
                restartAnalysis = true
                running.cancel()
            } else if needsPhotoMeasurement() {
                startFindingJunk()
            } else if junkReport != nil {
                junkAnalysisFinished = true
                liveCheckFinished = true
                liveAnalysisProgress = 1
                saveResults()
            }
        } catch let error as PhotoScanError {
            scanError = error
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Selection

    func toggleSelection(_ id: MediaItem.ID) {
        // Only items the latest scan found can be picked.
        guard lists.ids.contains(id) else { return }
        selection.toggle(id)
    }

    /// Picks or unpicks many items in one go.
    func setSelected(_ selected: Bool, _ ids: some Sequence<MediaItem.ID>) {
        if selected {
            selection.select(ids.filter(lists.ids.contains))
        } else {
            selection.deselect(ids)
        }
    }

    func clearSelection() {
        selection.clear()
    }

    /// The picked items, biggest first. Looked up by ID, so picking in a big
    /// library doesn't walk every item on each redraw.
    var selectedItems: [MediaItem] {
        selection.ids.compactMap { lists.itemsByID[$0] }
            .sorted { ($0.currentBytes, $1.id) > ($1.currentBytes, $0.id) }
    }

    /// The scan's items in `group` (everything when nil), biggest first, sorted once per scan.
    func items(in group: ScanGroup?) -> [MediaItem] {
        guard let group else { return libraryScan?.items ?? [] }
        return lists.itemsByGroup[group] ?? []
    }

    /// One scanned item by ID, if the latest scan has it.
    func item(_ id: MediaItem.ID) -> MediaItem? { lists.itemsByID[id] }

    /// Scans again when the app comes back to the front, so photos taken or
    /// deleted in Photos meanwhile show up without a tap. Quiet: it never asks
    /// for access, never runs during a change, and at most once every few seconds.
    func rescanOnReturn() async {
        guard libraryScan != nil, !isScanning, !isChanging, Date().timeIntervalSince(lastReturnScan) > 10 else { return }
        await refreshPhotoAccess()
        guard photoAccess.canRead else { return }
        lastReturnScan = Date()
        await scanLibrary()
    }

    var convertibleLivePhotos: [MediaItem] { lists.convertibleLivePhotos }

    /// Screenshots still saved as PNG, biggest first.
    var resavableScreenshots: [MediaItem] { lists.resavableScreenshots }

    /// What re-saving every PNG screenshot could save, estimated.
    var screenshotSaving: Int64 { lists.screenshotSaving }

    /// Bursts that still have more than one shot.
    var bursts: [Burst] { lists.bursts }

    /// Videos that can be compressed or trimmed, biggest first.
    var shrinkableVideos: [MediaItem] { lists.shrinkableVideos }

    /// Videos the shrink tool leaves alone: slo-mo, Cinematic, ProRes and very small ones.
    var videosLeftAlone: Int { lists.videoCount - lists.shrinkableVideos.count }

    /// What Live Photos to stills could save: the suggested ones once the
    /// photos have been checked, every Live Photo before that.
    var livePhotoSaving: Int64 {
        // Until every Live Photo has been checked, this is the whole video portion.
        // The precise figure replaces it the moment that check finishes.
        guard liveCheckFinished, suggestedLivePhotos != nil else { return lists.livePhotoSaving }
        return suggestedLiveSaving
    }

    /// What keeping the suggested shot of each burst could save.
    var burstSaving: Int64 { lists.burstSaving }

    /// What shrinking every video with the smaller option, untrimmed, could save.
    var videoSaving: Int64 { lists.videoSaving }

    // MARK: Duplicates + junk

    /// Measures any photos not measured yet, then updates the junk report, and
    /// returns when that's done. Read-only. If it's already running, this
    /// waits for the run in progress.
    func findJunk() async {
        startFindingJunk()
        // A run that was stopped because the library changed starts again by
        // itself, so wait for whichever run is the last one.
        while let task = junkTask {
            await task.value
            if junkTask == task { break }
        }
    }

    /// Starts `findJunk` without waiting for it. A whole library takes a
    /// while the first time; measurements are saved as they're made, so a run
    /// that's cut short picks up where it stopped.
    func startFindingJunk() {
        // Already done for this scan: opening a tool must not put the bar back
        // and run the whole pass again.
        guard junkTask == nil, libraryScan != nil, !junkAnalysisFinished else { return }
        isAnalyzing = true
        analysisStage = .preparing
        analysisProgress = 0
        analysisDone = 0
        analysisTotal = 0
        junkTask = Task { [weak self] in
            await self?.measurePhotos()
            guard let self else { return }
            self.junkTask = nil
            if self.restartAnalysis {
                // The library changed while this ran. Go again on the new one;
                // what was measured is kept, so only the rest is looked at.
                self.restartAnalysis = false
                self.startFindingJunk()
            }
            if self.junkTask == nil {
                self.isAnalyzing = false
                self.analysisStage = .idle
            }
        }
    }

    /// Photos that still need a measurement. Videos and burst shots have their own tools.
    private func needsPhotoMeasurement() -> Bool {
        guard let items = libraryScan?.items else { return false }
        return items.contains { $0.category != .video && $0.burstID == nil && needsMeasuring($0) }
    }

    private func measurePhotos() async {
        guard let scan = libraryScan else { return }
        analysisRun += 1
        let run = analysisRun
        let store = signalsStore
        await loadSavedSignals()
        // The library changed while the file was being read: start over on the new one.
        guard !Task.isCancelled else { return }
        let ids = lists.ids
        // Photos kept on a swipe that have since left the library are forgotten,
        // so the saved list doesn't grow for ever. Only with the whole library
        // in view: with picked photos, a kept one may just not be shared any more.
        if photoAccess == .granted, !ids.isEmpty, !swipeKept.isSubset(of: ids) {
            swipeKept.formIntersection(ids)
            swipeKeptDefaults?.set(Array(swipeKept), forKey: Self.swipeKeptKey)
        }
        let savedCount = photoSignals.count
        photoSignals = photoSignals.filter { ids.contains($0.key) }
        let dropped = savedCount - photoSignals.count
        unmeasurable.formIntersection(ids)

        // Videos and burst shots aren't measured; they have their own tools.
        // Measurements from an older version of the app are made again.
        // Live Photos go first: their screen can finish as soon as they have,
        // without waiting for every other photo in the library.
        let liveIDs = Set(lists.convertibleLivePhotos.map(\.id))
        var measurable = 0
        let pending = scan.items.enumerated().filter { _, item in
            guard item.category != .video, item.burstID == nil else { return false }
            measurable += 1
            return needsMeasuring(item)
        }.sorted { lhs, rhs in
            let leftLive = liveIDs.contains(lhs.element.id)
            let rightLive = liveIDs.contains(rhs.element.id)
            if leftLive != rightLive { return leftLive }
            return lhs.offset < rhs.offset
        }.map(\.element)
        let outdated = pending.contains { photoSignals[$0.id] != nil }
        // Photos measured before this run count as done, so picking up a run
        // that was cut short starts the bar where it stopped.
        let total = measurable
        let already = total - pending.count
        analysisTotal = total
        noteMeasured(Double(already), of: total)

        // Numbers from what's already saved, before the first new photo is measured.
        await publishLiveProgress()
        scheduleJunkReport()

        var done = 0
        var lastReport = Date()
        if !pending.isEmpty { analysisStage = .measuring }
        while done < pending.count, !Task.isCancelled {
            let batch = Array(pending[done..<min(done + Self.analysisBatch, pending.count)])
            let base = already + done
            let batchIDs = Set(batch.map(\.id))
            let liveTotal = lists.convertibleLivePhotos.count
            let liveBatch = batch.reduce(0) { $0 + (liveIDs.contains($1.id) ? 1 : 0) }
            // Only worked out while there are Live Photos in the batch, which is
            // the first few batches: it walks every Live Photo in the library.
            let liveBase = liveBatch == 0 ? 0 : lists.convertibleLivePhotos.reduce(0) { count, item in
                guard !batchIDs.contains(item.id) else { return count }
                let checked = item.traits.contains(.favorite)
                    || (photoSignals[item.id]?.version ?? 0) >= PhotoSignals.currentVersion
                    || unmeasurable.contains(item.id)
                return count + (checked ? 1 : 0)
            }
            let found = await photoAnalyzer.analyze(batch) { [weak self] value in
                let measured = Double(base) + value * Double(batch.count)
                let live = liveTotal > 0 && liveBatch > 0
                    ? min(1, (Double(liveBase) + value * Double(liveBatch)) / Double(liveTotal))
                    : nil
                Task { @MainActor in
                    // A stopped run's last few photos mustn't move the next run's bar.
                    guard let self, self.isAnalyzing, self.analysisRun == run else { return }
                    self.noteMeasured(measured, of: total)
                    if let live, live > self.liveAnalysisProgress { self.liveAnalysisProgress = live }
                }
            }
            photoSignals.merge(found) { _, new in new }
            if !found.isEmpty {
                await Task.detached(priority: .utility) { store.append(found) }.value
            }
            // Stopped part-way through the batch: what was measured is kept, and
            // the rest isn't counted as looked at.
            if Task.isCancelled { break }
            done += batch.count
            // A photo Photos couldn't hand over (usually one still in iCloud) is
            // left for the next launch. Trying it again after every cleanup made
            // each one wait out its timeout all over again.
            unmeasurable.formUnion(batchIDs.subtracting(found.keys))
            noteMeasured(Double(already + done), of: total)
            // Live Photos are all in the first batches; after those there's nothing new to say.
            if liveBatch > 0 { await publishLiveProgress() }
            // A fresh report while measuring, without making the next photo wait for it.
            // Comparing a whole library takes CPU that measuring needs, so the
            // longer a report takes, the further apart they are. The last batch
            // doesn't get one: the full report follows straight after it.
            let gap = max(Self.reportInterval, lastReportDuration * 6)
            if reportTask == nil, done < pending.count, Date().timeIntervalSince(lastReport) > gap {
                scheduleJunkReport()
                lastReport = Date()
            }
        }
        // The library changed under this run. The next one finishes the job.
        guard !Task.isCancelled else { return }
        analysisStage = .comparing
        // Photos that are gone pile up in the saved file, and so do
        // measurements that were made again; tidy it now and then.
        if dropped > max(500, photoSignals.count / 5) || outdated {
            let current = photoSignals
            await Task.detached(priority: .utility) { store.rewrite(current) }.value
        }
        noteMeasured(Double(total), of: total)
        await publishLiveProgress()
        // An interim report still being worked out is out of date now; the
        // full one below replaces it without waiting for it. It's cancelled, not
        // just forgotten: one that hadn't started yet would otherwise start after
        // the full one, take a newer generation, and make the full one drop its
        // result, leaving no report when this pass says it's finished.
        reportTask?.cancel()
        reportTask = nil
        await updateJunkReport()
        junkAnalysisFinished = !Task.isCancelled && libraryScan?.date == scan.date
        if junkAnalysisFinished { saveResults() }
    }

    /// Reads the measurements saved by earlier launches, once.
    private func loadSavedSignals() async {
        if savedSignalsLoad == nil {
            let store = signalsStore
            savedSignalsLoad = Task { [weak self] in
                let saved = await Task.detached(priority: .userInitiated) { store.load() }.value
                self?.photoSignals.merge(saved) { current, _ in current }
            }
        }
        await savedSignalsLoad?.value
    }

    /// Shows a saved answer as if the photo check had just finished on this library.
    private func adopt(_ saved: SavedResults) {
        junkReport = saved.report
        junkSaving = saved.report.suggestedBytes
        allSwipeCandidates = SwipeCandidate.all(from: saved.report)
        publishSwipeFeed()
        let livePhotos = lists.convertibleLivePhotos
        let suggested = livePhotos.filter { saved.liveKeepReasons[$0.id] == nil }
        liveKeepReasons = saved.liveKeepReasons
        suggestedLivePhotos = suggested
        suggestedLiveSaving = suggested.reduce(Int64(0)) { $0 + $1.livePhotoVideoBytes }
        photoCleanupPlan = PhotoCleanupPlan(report: saved.report, livePhotos: suggested)
        liveCheckFinished = true
        liveAnalysisProgress = 1
        analysisProgress = 1
        junkAnalysisFinished = true
    }

    /// Saves the finished answer for the library it was worked out on.
    private func saveResults() {
        guard junkAnalysisFinished, let report = junkReport, let keep = liveKeepReasons, let scan = libraryScan else { return }
        let store = resultsStore
        let build = Self.buildStamp
        Task.detached(priority: .utility) {
            store.save(SavedResults(fingerprint: LibraryFingerprint.of(scan.items), build: build, date: Date(),
                                    report: report, liveKeepReasons: keep))
        }
    }

    /// Changes with every build of the app, so a build that judges photos
    /// differently never shows an answer an older one worked out.
    nonisolated static let buildStamp: String = {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] ?? "")-\(info?["CFBundleVersion"] ?? "")"
        // Builds made while developing keep the same version, so the app's own date tells them apart.
        let built = Bundle.main.executableURL
            .flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }
        return "\(version)-\(built?.timeIntervalSince1970 ?? 0)"
    }()

    /// Whether `item` should be measured on this run: not measured yet (or by
    /// an older version), and not one Photos already failed to hand over.
    private func needsMeasuring(_ item: MediaItem) -> Bool {
        (photoSignals[item.id]?.version ?? 0) < PhotoSignals.currentVersion && !unmeasurable.contains(item.id)
    }

    /// Moves the bar and the count forward, never back, and only when they change:
    /// every write redraws the loader.
    private func noteMeasured(_ measured: Double, of total: Int) {
        let progress = total > 0 ? min(1, measured / Double(total)) : 1
        if progress > analysisProgress { analysisProgress = progress }
        let done = min(total, Int(measured))
        if done > analysisDone { analysisDone = done }
    }

    /// Starts a junk report if one isn't already running. Measuring keeps going either way.
    private func scheduleJunkReport() {
        guard reportTask == nil else { return }
        reportToken += 1
        let token = reportToken
        reportTask = Task { [weak self] in
            await self?.updateJunkReport()
            guard let self, self.reportToken == token else { return }
            self.reportTask = nil
        }
    }

    /// Works the report out off the main thread: comparing every photo with
    /// every other takes a moment on a big library.
    private func updateJunkReport() async {
        // A cancelled pass mustn't claim a newer generation than the one replacing it.
        guard !Task.isCancelled else { return }
        reportGeneration += 1
        let generation = reportGeneration
        let items = libraryScan?.items ?? []
        let signals = photoSignals
        let started = Date()
        let (report, candidates) = await Task.detached(priority: .userInitiated) {
            let report = JunkFinder.find(in: items, signals: signals, now: Date())
            return (report, SwipeCandidate.all(from: report))
        }.value
        lastReportDuration = Date().timeIntervalSince(started)
        // A newer pass started while this one was comparing photos. Drop this result.
        guard generation == reportGeneration, !Task.isCancelled else { return }
        // The same answer as last time is left alone, so screens showing it don't redraw.
        if junkReport != report {
            junkReport = report
            junkSaving = report.suggestedBytes
            allSwipeCandidates = candidates
            publishSwipeFeed()
        }
        await publishLiveProgress()
    }

    /// Which Live Photos a still would do for, from measurements made so far.
    /// An older measurement doesn't count: it's being made again.
    private func publishLiveProgress() async {
        let livePhotos = lists.convertibleLivePhotos
        let signals = photoSignals
        let skipped = unmeasurable
        let (keep, suggested, doneCount) = await Task.detached(priority: .userInitiated) {
            // Only the Live Photos' own measurements are looked up, not the whole library's.
            var current: [MediaItem.ID: PhotoSignals] = [:]
            for item in livePhotos {
                if let found = signals[item.id], found.version >= PhotoSignals.currentVersion { current[item.id] = found }
            }
            let keep = LiveStills.keepReasons(for: livePhotos, signals: current)
            let suggested = livePhotos.filter { keep[$0.id] == nil }
            let done = livePhotos.reduce(into: 0) { count, item in
                if item.traits.contains(.favorite) || current[item.id] != nil || skipped.contains(item.id) {
                    count += 1
                }
            }
            return (keep, suggested, done)
        }.value
        guard !Task.isCancelled else { return }
        // Each of these redraws the screens that read it, so only real changes are written.
        if liveKeepReasons != keep { liveKeepReasons = keep }
        if suggestedLivePhotos != suggested {
            suggestedLivePhotos = suggested
            suggestedLiveSaving = suggested.reduce(Int64(0)) { $0 + $1.livePhotoVideoBytes }
        }
        if let junkReport {
            let plan = PhotoCleanupPlan(report: junkReport, livePhotos: suggested)
            if photoCleanupPlan != plan { photoCleanupPlan = plan }
        }
        let total = livePhotos.count
        let progress = total == 0 ? 1 : Double(doneCount) / Double(total)
        if liveAnalysisProgress != progress { liveAnalysisProgress = progress }
        let finished = total == 0 || doneCount == total
        if liveCheckFinished != finished { liveCheckFinished = finished }
    }

    /// Removes the approved duplicates and junk, keeping the picked copy of each
    /// duplicate, then opens the Recently Deleted guide. Refuses if a removal
    /// would take every copy, or if a kept copy has left the library. Returns nil
    /// on success, or why nothing changed.
    @discardableResult
    func removeJunk(_ remove: Set<MediaItem.ID>, keeping keepers: Set<MediaItem.ID>) async -> PhotoChangeError? {
        if let refusal = await checkJunkRemoval(remove, keeping: keepers) { return refusal }
        return await delete(approved: remove)
    }

    /// One-tap Photo Cleanup: removes the approved duplicates and junk (with
    /// the same checks as `removeJunk`), then turns the approved Live Photos
    /// into stills, and opens one guide for both. If the removal worked but
    /// the stills didn't, the guide still opens for what was removed.
    @discardableResult
    func cleanUpPhotos(_ plan: PhotoCleanupPlan) async -> PhotoChangeError? {
        if !plan.remove.isEmpty, let refusal = await checkJunkRemoval(plan.remove, keeping: plan.keepers) { return refusal }
        let convert = plan.convert.subtracting(plan.remove)
        return await change(plan.remove.union(convert)) { changes in
            var receipt: DeletionReceipt?
            if !plan.remove.isEmpty { receipt = try await changes.delete(plan.remove) }
            var stills: [StillConversion] = []
            if !convert.isEmpty {
                do {
                    stills = try await changes.convertLivePhotosToStills(convert)
                } catch {
                    // Nothing changed yet: report it as usual.
                    guard receipt != nil else { throw error }
                    self.errorMessage = L("Removed the duplicates and junk, but couldn't turn the Live Photos into stills: \(error.localizedDescription)")
                }
            }
            let removed = Array(receipt?.deleted ?? []) + stills.map(\.originalID)
            let bytes = (receipt?.deletedBytes ?? 0) + stills.reduce(Int64(0)) { $0 + $1.savedBytes }
            return CleanupGuide(kind: .photoCleanup(receipt, stills), removedIDs: removed, expectedBytes: bytes)
        }
    }

    /// Why a duplicates-and-junk removal must not go ahead, or nil if it can.
    private func checkJunkRemoval(_ remove: Set<MediaItem.ID>, keeping keepers: Set<MediaItem.ID>) async -> PhotoChangeError? {
        guard let junkReport else { return .junkChanged(L("Nothing has been found yet.")) }
        do {
            try junkReport.validate(remove: remove, keepers: keepers)
        } catch let error as PhotoChangeError {
            return error
        } catch {
            return .verificationFailed(error.localizedDescription)
        }
        // A kept copy that left the library means removing the others could lose the photo.
        if !keepers.isEmpty {
            switch await albumCheck(keepers) {
            case .success(let check) where !check.missing.isEmpty:
                return .junkChanged(L("A copy you chose to keep is no longer in your library."))
            case .failure(let error):
                return error
            case .success:
                break
            }
        }
        return nil
    }

    // MARK: Changes (approved items only)

    /// Like `safetyCheck`, but a failed check comes back as its result, so a
    /// screen can mark the items it can't touch instead of only showing an error.
    func albumCheck(_ ids: Set<MediaItem.ID>) async -> Result<SafetyCheck, PhotoChangeError> {
        switch await safetyCheck(ids) {
        case .failure(.unsafe(let check)): .success(check)
        case let other: other
        }
    }

    /// Checks the approved items against the library without changing anything.
    func safetyCheck(_ approved: Set<MediaItem.ID>) async -> Result<SafetyCheck, PhotoChangeError> {
        do {
            return .success(try await photoChanges.check(approved))
        } catch let error as PhotoChangeError {
            return .failure(error)
        } catch {
            return .failure(.verificationFailed(error.localizedDescription))
        }
    }

    /// Deletes exactly the items the person approved on the review screen, then
    /// opens the Recently Deleted guide. Returns nil on success, or why nothing changed.
    @discardableResult
    func delete(approved: Set<MediaItem.ID>) async -> PhotoChangeError? {
        await change(approved) { changes in
            let receipt = try await changes.delete(approved)
            return CleanupGuide(kind: .deleted(receipt), removedIDs: Array(receipt.deleted), expectedBytes: receipt.deletedBytes)
        }
    }

    /// Turns the approved Live Photos into stills, then opens the guide, since
    /// the originals wait in Recently Deleted. Returns nil on success, or why nothing changed.
    @discardableResult
    func convertToStills(approved: Set<MediaItem.ID>) async -> PhotoChangeError? {
        await change(approved) { changes in
            let results = try await changes.convertLivePhotosToStills(approved)
            let saved = results.reduce(Int64(0)) { $0 + $1.savedBytes }
            // A nearly full phone only has room for some of the stills.
            let left = approved.count - results.count
            if left > 0 {
                self.errorMessage = L("Made \(results.count == 1 ? L("1 still") : L("\(results.count) stills")). There wasn't room for the other \(left) yet: empty Recently Deleted, then run it again.")
            }
            return CleanupGuide(kind: .convertedLivePhotos(results), removedIDs: results.map(\.originalID), expectedBytes: saved)
        }
    }

    /// Replaces the approved PNG screenshots with smaller HEIC copies, then
    /// opens the guide, since the PNGs wait in Recently Deleted. Returns nil on
    /// success, or why nothing changed.
    @discardableResult
    func resaveScreenshots(approved: Set<MediaItem.ID>) async -> PhotoChangeError? {
        await change(approved) { changes in
            let receipt = try await changes.resaveScreenshots(approved)
            return CleanupGuide(kind: .resavedScreenshots(receipt), removedIDs: receipt.resaved.map(\.originalID),
                                expectedBytes: receipt.savedBytes)
        }
    }

    /// Keeps the picked shot of each burst and moves the burst's other shots to
    /// Recently Deleted, then opens the guide. `keepers` maps burst ID to the
    /// picked shot. Returns nil on success, or why nothing changed.
    @discardableResult
    func keepBurstPicks(_ keepers: [String: MediaItem.ID]) async -> PhotoChangeError? {
        let keep = Set(keepers.values)
        let remove = Set(bursts.filter { keepers[$0.id] != nil }.flatMap(\.shots).map(\.id)).subtracting(keep)
        return await change(remove) { changes in
            let receipt = try await changes.keepBurstPicks(keep: keep, remove: remove)
            return CleanupGuide(kind: .keptBurstPicks(receipt), removedIDs: Array(receipt.removed), expectedBytes: receipt.removedBytes)
        }
    }

    /// Makes a smaller copy of one video and measures it. Nothing in Photos changes.
    func prepareVideo(_ id: MediaItem.ID, edit: VideoEdit) async -> Result<PreparedVideo, PhotoChangeError> {
        guard !isChanging else { return .failure(.cancelled) }
        isChanging = true
        defer { isChanging = false }
        do {
            return .success(try await photoChanges.prepareVideo(id, edit: edit))
        } catch let error as PhotoChangeError {
            return .failure(error)
        } catch {
            return .failure(.exportFailed(error.localizedDescription))
        }
    }

    /// Swaps the original video for its prepared copy, then opens the guide,
    /// since the original waits in Recently Deleted. Returns nil on success, or why nothing changed.
    @discardableResult
    func replaceVideo(with prepared: PreparedVideo) async -> PhotoChangeError? {
        await change([prepared.originalID]) { changes in
            let result = try await changes.replaceVideo(with: prepared)
            // The copy already takes its space, so emptying Recently Deleted gives back the whole original.
            return CleanupGuide(kind: .shrunkVideo(result), removedIDs: [result.originalID], expectedBytes: result.originalBytes)
        }
    }

    func discard(_ prepared: PreparedVideo) async {
        await photoChanges.discard(prepared)
    }

    /// Where "shrink all at once" is: how many copies are made out of how many.
    private(set) var videoBatchProgress: (done: Int, total: Int)?
    /// About how long the rest of "shrink all at once" will take, from how fast
    /// the copies so far went. Nil until the first copy is made.
    private(set) var videoBatchSecondsLeft: TimeInterval?

    /// "Shrink all at once": makes a smaller full-length copy of each approved
    /// video at its quality, one at a time, then swaps every copy that came out
    /// clearly smaller in one Photos change (one iOS prompt), then opens the
    /// guide. Videos whose copy wouldn't save space are left alone. Returns nil
    /// on success, or why nothing changed.
    @discardableResult
    func shrinkVideos(_ qualities: [MediaItem.ID: VideoQuality]) async -> PhotoChangeError? {
        let videos = shrinkableVideos.filter { qualities[$0.id] != nil }
        guard !videos.isEmpty else { return .unsafe(SafetyCheck(approved: [])) }
        guard videoBatchTask == nil else { return .cancelled }
        videoBatchProgress = (0, videos.count)
        // Its own task, so Cancel (or iOS running out of background time) can stop it.
        let task = Task { await self.runVideoBatch(videos, qualities) }
        videoBatchTask = task
        let result = await task.value
        videoBatchTask = nil
        videoBatchProgress = nil
        videoBatchSecondsLeft = nil
        return result
    }

    /// The running "shrink all at once", if any.
    private var videoBatchTask: Task<PhotoChangeError?, Never>?

    /// Stops "shrink all at once". The copy being made is dropped, the copies
    /// already made are thrown away, and nothing in Photos changes.
    func cancelVideoBatch() {
        videoBatchTask?.cancel()
    }

    private func runVideoBatch(_ videos: [MediaItem], _ qualities: [MediaItem.ID: VideoQuality]) async -> PhotoChangeError? {
        await change(Set(videos.map(\.id))) { changes in
            var prepared: [PreparedVideo] = []
            var skipped = 0
            var failed = 0
            var failure: PhotoChangeError?
            // Every copy has to fit beside its original until Recently Deleted is
            // emptied. Half of what's free is the most the copies may take; the
            // videos that don't fit wait for the next run.
            let budget = self.deviceStorage.map { max($0.availableBytes, $0.availableForImportantUsageBytes) / 2 }
            var planned: Int64 = 0
            var waiting = 0
            // Copying takes about as long per second of video each time, so the
            // time left is worked out from the seconds of video still to go.
            let started = Date()
            let totalLength = videos.reduce(0) { $0 + max($1.duration ?? 0, 1) }
            var doneLength: TimeInterval = 0
            do {
                for (index, item) in videos.enumerated() {
                    self.videoBatchProgress = (index, videos.count)
                    if doneLength > 0 {
                        let rate = Date().timeIntervalSince(started) / doneLength
                        self.videoBatchSecondsLeft = rate * (totalLength - doneLength)
                    }
                    defer { doneLength += max(item.duration ?? 0, 1) }
                    try Task.checkCancellation()
                    let edit = VideoEdit(quality: qualities[item.id] ?? .sameQuality, trim: .full(item.duration ?? 0))
                    if let budget, !prepared.isEmpty, planned + VideoShrink.estimatedBytes(for: item, edit: edit) > budget {
                        waiting = videos.count - index
                        break
                    }
                    do {
                        let copy = try await changes.prepareVideo(item.id, edit: edit)
                        planned += copy.newBytes
                        prepared.append(copy)
                    } catch PhotoChangeError.videoNotSmaller {
                        skipped += 1
                    } catch PhotoChangeError.videoUnsupported {
                        skipped += 1
                    } catch let error as PhotoChangeError {
                        // One video that can't be copied (no space left, or it couldn't
                        // be fetched from iCloud) doesn't stop the ones already made.
                        guard case .exportFailed = error else { throw error }
                        failure = error
                        failed += 1
                    }
                }
                try Task.checkCancellation()
                self.videoBatchProgress = (videos.count, videos.count)
                guard !prepared.isEmpty else { throw failure ?? PhotoChangeError.videoNotSmaller }
                let results = try await changes.replaceVideos(with: prepared)
                var notes: [String] = []
                if waiting > 0 {
                    notes.append(waiting == 1
                        ? L("1 more video is waiting for room: empty Recently Deleted, then shrink again.")
                        : L("\(waiting) more videos are waiting for room: empty Recently Deleted, then shrink again."))
                }
                if failed > 0 {
                    notes.append(failed == 1
                        ? L("Couldn't shrink 1 of the videos; the ones that worked were swapped in.")
                        : L("Couldn't shrink \(failed) of the videos; the ones that worked were swapped in."))
                }
                if !notes.isEmpty { self.errorMessage = notes.joined(separator: " ") }
                // The copies are made after the baseline, so emptying Recently
                // Deleted only gives back originals minus copies.
                return CleanupGuide(
                    kind: .shrunkVideos(results, skipped: skipped),
                    removedIDs: results.map(\.originalID),
                    expectedBytes: results.reduce(Int64(0)) { $0 + $1.savedBytes }
                )
            } catch {
                for copy in prepared { await changes.discard(copy) }
                throw error
            }
        }
    }

    private func change(
        _ approved: Set<MediaItem.ID>,
        _ work: (any PhotoChangeService) async throws -> CleanupGuide
    ) async -> PhotoChangeError? {
        guard !approved.isEmpty else { return .unsafe(SafetyCheck(approved: [])) }
        guard !isChanging else { return .cancelled }
        isChanging = true
        defer { isChanging = false }

        // Free space before anything changes, to measure what comes back.
        await refreshDeviceStorage()
        let baseline = deviceStorage
        do {
            let guide = try await work(photoChanges)
            if let baseline {
                reclaim = ReclaimMeasurement(baseline: baseline, expectedBytes: guide.expectedBytes)
                freed.open(guide.resultSource, title: guide.resultTitle, baseline: baseline, expectedBytes: guide.expectedBytes)
                saveFreed()
            }
            lastReclaimCheck = nil
            waitingDismissed = false
            selection.deselect(approved)
            isSelecting = false
            lastGuide = guide
            if isReviewing {
                pendingGuide = guide
                isReviewing = false
            } else {
                self.guide = guide
            }
            // Re-read the library so the Library tab shows what's really there now.
            await scanLibrary()
            return nil
        } catch let error as PhotoChangeError {
            return error
        } catch is CancellationError {
            return .cancelled
        } catch {
            return .verificationFailed(error.localizedDescription)
        }
    }

    /// Reads free space a few times over several seconds for the guide's
    /// "space back" figure, because iOS can take a moment to count the space
    /// from an emptied Recently Deleted. Stops early once the space is back.
    /// Apps can't look inside Recently Deleted, so free space is the proof.
    func checkReclaim(readings: Int = 15, every interval: Duration = .seconds(2)) async {
        guard !isCheckingReclaim else { return }
        isCheckingReclaim = true
        defer { isCheckingReclaim = false }
        let before = reclaim?.reclaimedBytes ?? 0
        for index in 0..<max(1, readings) {
            if index > 0 { try? await Task.sleep(for: interval) }
            if Task.isCancelled { break }
            await refreshDeviceStorage()
            if reclaim?.isDone != false { break }
        }
        lastReclaimCheck = ReclaimCheck(date: Date(), gainedBytes: (reclaim?.reclaimedBytes ?? 0) - before)
    }

    /// Called once the review sheet has finished closing.
    func presentPendingGuide() {
        guard let pendingGuide else { return }
        self.pendingGuide = nil
        guide = pendingGuide
    }

    /// Opens the latest guide again, for when space is still waiting in Recently Deleted.
    func reopenGuide() {
        guide = lastGuide
    }

    /// Space still waiting in Recently Deleted from the latest cleanup, if any.
    /// Nil once the person dismissed the reminder, or after 30 days, when iOS
    /// has emptied Recently Deleted by itself. With iCloud Photos set to
    /// Optimize iPhone Storage the full amount never comes back (part of it
    /// was only in iCloud), so the reminder must not be able to stay for ever.
    var spaceWaiting: Int64? {
        guard let reclaim, !reclaim.isDone, reclaim.expectedBytes > 0, !waitingDismissed,
              Date().timeIntervalSince(reclaim.baseline.date) < 30 * 86_400 else { return nil }
        return reclaim.expectedBytes - reclaim.reclaimedBytes
    }

    /// Hides Home's "waiting in Recently Deleted" reminder until the next cleanup.
    func dismissSpaceWaiting() {
        waitingDismissed = true
    }

    func closeGuide() {
        guide = nil
    }

    // MARK: Files cleanup

    /// Starts working with the folder the person just picked, and scans it. Read-only.
    func pick(folder: URL) async {
        pickedFolder = folder
        folderScan = nil
        fileReport = nil
        lastFileDeletion = nil
        fileReclaim = nil
        await scanFolder()
    }

    /// Reads the picked folder again. Read-only.
    func scanFolder() async {
        guard let pickedFolder, !isScanningFolder else { return }
        isScanningFolder = true
        defer { isScanningFolder = false }
        do {
            let scan = try await folderFiles.scan(pickedFolder)
            folderScan = scan
            fileReport = FileCleanup.report(for: scan, now: Date())
            folderError = nil
        } catch let error as FileChangeError {
            folderError = error
        } catch {
            folderError = .verificationFailed(error.localizedDescription)
        }
    }

    /// Deletes exactly the approved files from the picked folder for good, then
    /// scans it again and measures free space. Refuses if a deletion would take
    /// every copy of a duplicate. Returns nil on success, or why nothing was deleted.
    @discardableResult
    func deleteFiles(_ approved: [FileItem], keeping keepers: [FileItem]) async -> FileChangeError? {
        guard let pickedFolder, let fileReport, !approved.isEmpty else { return .changed(L("Nothing was approved.")) }
        guard !isChanging else { return .changed(L("Something else is still running.")) }
        do {
            try fileReport.validate(remove: Set(approved.map(\.id)), keepers: Set(keepers.map(\.id)))
        } catch let error as FileChangeError {
            return error
        } catch {
            return .verificationFailed(error.localizedDescription)
        }
        isChanging = true
        defer { isChanging = false }

        await refreshDeviceStorage()
        let baseline = deviceStorage
        do {
            let receipt = try await folderFiles.delete(approved, keeping: keepers, in: pickedFolder)
            lastFileDeletion = receipt
            if let baseline {
                fileReclaim = ReclaimMeasurement(baseline: baseline, expectedBytes: receipt.deletedBytes)
                let count = receipt.deleted.count
                freed.open(.files, title: count == 1 ? L("Deleted 1 file") : L("Deleted \(count) files"), baseline: baseline, expectedBytes: receipt.deletedBytes)
                saveFreed()
            }
            // Files skip Recently Deleted, so the space should be back already.
            await refreshDeviceStorage()
            if let deviceStorage { fileReclaim?.record(deviceStorage) }
            await scanFolder()
            return nil
        } catch let error as FileChangeError {
            await scanFolder()
            return error
        } catch {
            return .verificationFailed(error.localizedDescription)
        }
    }

    // MARK: Guides for other apps

    func open(_ guide: OtherAppGuide) {
        closeOtherAppGuide()
        otherAppGuide = guide
    }

    /// Takes the guide's starting reading, so its free-space check measures
    /// only what changed while it was open.
    func startMeasuring(_ guide: OtherAppGuide) async {
        guard guideEntry == nil else { return }
        await refreshDeviceStorage()
        guard otherAppGuide == guide, guideEntry == nil, let baseline = deviceStorage else { return }
        guideEntry = freed.open(.guides, title: guide.title, baseline: baseline)
        saveFreed()
    }

    /// Free space the open guide has given back so far.
    var guideFreedBytes: Int64 {
        guideEntry.flatMap { freed[$0]?.measuredBytes } ?? 0
    }

    /// Reads free space a few times, since iOS can take a moment to count
    /// space another app just gave back.
    func checkGuide(readings: Int = 3, every interval: Duration = .seconds(2)) async {
        guard !isCheckingGuide else { return }
        isCheckingGuide = true
        defer { isCheckingGuide = false }
        for index in 0..<max(1, readings) {
            if index > 0 { try? await Task.sleep(for: interval) }
            if Task.isCancelled { break }
            await refreshDeviceStorage()
        }
    }

    /// Ends the guide's measurement. A guide that gave nothing back leaves no entry.
    func closeOtherAppGuide() {
        if let guideEntry {
            freed.close(guideEntry)
            saveFreed()
        }
        guideEntry = nil
        otherAppGuide = nil
    }

    // MARK: Results

    /// Clears the results to start counting again. Changes nothing on the phone.
    func resetResults() {
        freed = FreedLedger()
        guideEntry = nil
        saveFreed()
    }

    private func saveFreed() {
        guard !showingSampleResults else { return }
        try? freedStore.save(freed)
    }

    // MARK: Navigation

    func showLibrary(group: ScanGroup?) {
        libraryGroup = group
        selectedTab = .library
    }
}

// MARK: - Previews

extension AppModel {
    /// A model already filled with sample readings and scan results, for SwiftUI previews.
    static func preview(items: [MediaItem] = []) -> AppModel {
        let model = AppModel()
        model.deviceStorage = StorageSnapshot(
            date: Date(),
            totalBytes: 127_400_000_000,
            availableBytes: 2_290_000_000,
            availableForImportantUsageBytes: 9_100_000_000
        )
        (model.libraryScan, model.lists) = organize(items)
        model.photoAccess = .granted
        return model
    }

    /// Sample results for previews and screenshots. Kept in memory only.
    func showSampleResults() {
        let start = Date().addingTimeInterval(-3_600)
        var free: Int64 = 2_290_000_000
        func reading(_ minutes: Double) -> StorageSnapshot {
            StorageSnapshot(date: start.addingTimeInterval(minutes * 60), totalBytes: 127_400_000_000,
                            availableBytes: free, availableForImportantUsageBytes: free)
        }
        var ledger = FreedLedger()
        let actions: [(source: FreedSource, title: String, bytes: Int64)] = [
            (.photos, L("Deleted 14 items"), 1_840_000_000),
            (.videos, L("Trimmed and shrank a video"), 610_000_000),
            (.files, L("Deleted 3 files"), 420_000_000),
            (.guides, "WhatsApp", 2_130_000_000),
        ]
        for (index, action) in actions.enumerated() {
            let minutes = Double(index) * 10
            let id = ledger.open(action.source, title: action.title, baseline: reading(minutes),
                                 expectedBytes: action.source == .guides ? 0 : action.bytes)
            free += action.bytes
            ledger.record(reading(minutes + 5))
            ledger.close(id)
        }
        showingSampleResults = true
        freed = ledger
        deviceStorage = reading(50)
    }
}

/// What each tool works on in one scan, sorted and totalled once.
struct LibraryLists: Sendable {
    var ids: Set<MediaItem.ID> = []
    /// Every item by ID, and each Library group's items biggest first.
    var itemsByID: [MediaItem.ID: MediaItem] = [:]
    var itemsByGroup: [ScanGroup: [MediaItem]] = [:]
    var convertibleLivePhotos: [MediaItem] = []
    var resavableScreenshots: [MediaItem] = []
    var bursts: [Burst] = []
    var shrinkableVideos: [MediaItem] = []
    var videoCount = 0
    var livePhotoSaving: Int64 = 0
    var screenshotSaving: Int64 = 0
    var burstSaving: Int64 = 0
    var videoSaving: Int64 = 0

    init() {}

    init(_ scan: LibraryScan) {
        var burstShots: [MediaItem] = []
        ids.reserveCapacity(scan.items.count)
        itemsByID.reserveCapacity(scan.items.count)
        // scan.items is already biggest first, so each group's list is too.
        for item in scan.items {
            ids.insert(item.id)
            itemsByID[item.id] = item
            for group in ScanGroup.allCases where group.includes(item) {
                itemsByGroup[group, default: []].append(item)
            }
            if item.isConvertibleLivePhoto {
                convertibleLivePhotos.append(item)
                livePhotoSaving += item.livePhotoVideoBytes
            }
            if ScreenshotResave.isResavable(item) {
                resavableScreenshots.append(item)
                screenshotSaving += ScreenshotResave.estimatedSaving(for: item)
            }
            if item.burstID != nil { burstShots.append(item) }
            if item.category == .video {
                videoCount += 1
                if item.isShrinkableVideo {
                    shrinkableVideos.append(item)
                    videoSaving += VideoShrink.estimatedSaving(for: item, edit: VideoEdit(quality: .smaller, trim: .full(item.duration ?? 0)))
                }
            }
        }
        // Biggest first, with the ID as a tie-breaker so the order is stable.
        resavableScreenshots.sort { ($0.currentBytes, $1.id) > ($1.currentBytes, $0.id) }
        shrinkableVideos.sort { ($0.currentBytes, $1.id) > ($1.currentBytes, $0.id) }
        bursts = Burst.all(in: burstShots)
        burstSaving = bursts.reduce(Int64(0)) { $0 + $1.savedBytes(keeping: $1.suggestedKeeper) }
    }
}
