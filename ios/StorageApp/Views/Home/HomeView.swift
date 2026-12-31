import StorageCore
import SwiftUI
import UIKit

/// Home, laid out like the best iPhone utilities: one summary at the top, one
/// clear next step, then everything else in short grouped lists.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases
    /// Re-reads the plan when onboarding finishes over Home.
    @AppStorage(OnboardingAnswers.completedKey) private var onboardingDone = false
    @State private var showingPaywall = false

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                    .writesIn()
                StorageSummaryCard().tourTarget("storage")
                    .drawsIn(section: 0)
                StorageHealthCard()
                    .drawsIn(section: 1)
                upNext.tourTarget("next")
                    .drawsIn(section: 2)
                if let scan = model.libraryScan, scan.total.count > 0 {
                    PhotoToolsSection(onPaywall: { showingPaywall = true })
                        .drawsIn(section: 3)
                }
                MoreSection().tourTarget("more")
                    .drawsIn(section: 4)
                SafetyFootnote()
                    .drawsIn(section: 5, outlined: false)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .background(PaperBackground())
        .featureTour(.home, enabled: onboardingDone && model.selectedTab == .home)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $model.isShowingResults) { ResultsView() }
        .fullScreenCover(isPresented: $showingPaywall) {
            PaywallFlow(context: PaywallContext(proBytes: model.proSaving))
                .environment(purchases)
                .tint(Theme.accent)
        }
        // Duplicates are checked again after a relaunch, so their row and the
        // plan show a real number even when the tool itself needs Pro.
        .task(id: model.libraryScan?.total.count) {
            if model.libraryScan != nil, !model.junkAnalysisFinished { await model.findJunk() }
        }
    }

    /// The onboarding picks, as a checklist. Needs a scan for its numbers.
    private var showsPlan: Bool {
        onboardingDone && model.libraryScan != nil && !OnboardingAnswers.load().picks.isEmpty
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            IllustrationView(.phoneSparkle, size: 40)
            Text("SimpleShrink")
                .font(.display(30))
                .boiling()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            // Testers had trouble finding the upgrade, so it sits at the top of Home too.
            if purchases.requiresPro {
                Button { showingPaywall = true } label: {
                    Label(L("Get Pro"), systemImage: "sparkles")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.mintSoft, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.accent, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .fixedSize()
            }
        }
        .padding(.top, 12)
    }

    /// The next step: scan, follow the plan (biggest free fix first, then the
    /// Pro picks that open the paywall), or the best tool for this album.
    /// Space still in Recently Deleted is a reminder under it, never instead
    /// of it: iOS can take a long time to count that space, and hiding the
    /// plan until it does stalled the free-then-Pro funnel.
    @ViewBuilder
    private var upNext: some View {
        VStack(alignment: .leading, spacing: 16) {
            if model.photoAccess == .limited {
                LimitedAccessCard()
            }
            if model.libraryScan == nil || model.libraryScan?.total.count == 0 {
                // Limited access with nothing picked, or a first scan that found
                // nothing: still offer a scan, so they aren't stuck with only Library.
                ScanCard()
            } else if showsPlan {
                PlanCard(picks: OnboardingAnswers.load().picks)
                    .transition(.opacity.combined(with: .move(edge: .top)).motionSafe)
            } else if let best = PhotoToolsSection.best(model, hasPro: !purchases.requiresPro) {
                BestNextCard(method: best, onPaywall: { showingPaywall = true })
            }
            if let waiting = model.spaceWaiting {
                SpaceWaitingCard(bytes: waiting)
            }
        }
    }
}

/// The phone's real free space, how full it is, and what the app has freed so far.
private struct StorageSummaryCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.replayTour) private var replayTour

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let snapshot = model.deviceStorage {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        SizeText(bytes: snapshot.availableBytes, style: .largeTitle, unitStyle: .title2, precision: .twoDecimals)
                        Text(L("free"))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                        // Room for the question mark laid over this corner.
                        Spacer(minLength: 26)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    UsageBar(fraction: snapshot.usedFraction)
                    HStack {
                        Text(L("\(ByteFormatter.string(snapshot.usedBytes, precision: .twoDecimals)) of \(ByteFormatter.string(snapshot.advertisedCapacityBytes)) used"))
                            .monospacedDigit()
                        Spacer(minLength: 8)
                        TimelineView(.periodic(from: .now, by: 30)) { context in
                            Text(Self.updatedText(since: snapshot.date, now: context.date))
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText(snapshot))
                .overlay(alignment: .topTrailing) { tourButton }
            } else if model.storageReadFailed {
                Text(L("Couldn't read this iPhone's storage."))
                    .font(.subheadline)
            } else {
                SketchSpinner(size: 26)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }

            if model.freed.total > 0 {
                Divider()
                Button {
                    model.isShowingResults = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundStyle(Theme.accent)
                        Text(L("You've freed \(ByteFormatter.string(model.freed.total, precision: .twoDecimals))"))
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        Text(L("Results"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(.primary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .sticker(padding: 18)
    }

    /// Replays Home's tour. On this card, not in the header, where it sat on top of Get Pro.
    private var tourButton: some View {
        Button { replayTour?() } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 20))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A full-size tap area that reaches into the card's padding.
        .padding(-12)
        .disabled(replayTour == nil)
        .accessibilityLabel(L("Show this screen's tour"))
    }

    private func accessibilityText(_ snapshot: StorageSnapshot) -> String {
        L("iPhone storage, \(ByteFormatter.accessibilityString(snapshot.availableBytes, precision: .twoDecimals)) free, \(ByteFormatter.accessibilityString(snapshot.usedBytes, precision: .twoDecimals)) of \(ByteFormatter.accessibilityString(snapshot.advertisedCapacityBytes)) used. ")
            + Self.updatedText(since: snapshot.date, now: Date())
    }

    /// "Updated just now", "Updated 5 min ago", "Updated 2 hr ago", or a date.
    static func updatedText(since date: Date, now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        switch minutes {
        case ..<1: return L("Updated just now")
        case ..<60: return L("Updated \(minutes) min ago")
        case ..<(24 * 60): return L("Updated \(minutes / 60) hr ago")
        default: return L("Updated \(date.formatted(date: .abbreviated, time: .shortened))")
        }
    }
}

/// Build Plan step 9: warns when space is low or shrinking fast, suggests a
/// restart, and shows what the restart gave back on the next open.
private struct StorageHealthCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let result = model.restartCoach.result {
            resultCard(result)
        } else if model.restartCoach.pending != nil {
            waitingCard
        } else if let warning = model.storageWarning {
            warningCard(warning)
        }
    }

    private func warningCard(_ warning: StorageWarning) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IllustrationView(.reset, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(warning))
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("a restart sometimes gives some back"))
                        .font(.hand(16))
                        .foregroundStyle(Theme.tomatoInk)
                }
            }
            Button(L("Show Me How")) { model.isShowingRestartGuide = true }
                .buttonStyle(.soft)
        }
        .card(padding: 16)
    }

    private var waitingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IllustrationView(.reset, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Waiting for your restart"))
                        .font(.headline)
                    Text(L("Open SimpleShrink again afterwards to see what came back."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                Button(L("Show Steps")) { model.isShowingRestartGuide = true }
                    .buttonStyle(.soft)
                Button(L("Not Now")) { model.cancelRestart() }
                    .font(.subheadline.weight(.semibold))
                    .padding(.leading, 8)
            }
        }
        .card(padding: 16)
    }

    private func resultCard(_ result: RestartResult) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IllustrationView(result.gaveSpaceBack ? .piggy : .reset, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                if result.gaveSpaceBack {
                    Text(L("You got back \(ByteFormatter.string(result.gainedBytes, precision: .twoDecimals)) from a restart"))
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("It's counted in your results."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text(L("The restart didn't free much this time"))
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("That's normal when iOS has little to tidy up. The cleanups below are where the space is."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button { model.dismissRestartResult() } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel(L("Dismiss"))
        }
        .card(padding: 16)
    }

    private func title(_ warning: StorageWarning) -> String {
        switch warning {
        case .low(let available):
            L("Only \(ByteFormatter.string(available, precision: .twoDecimals)) free")
        case .shrinking(let lost, let days):
            L("Free space dropped \(ByteFormatter.string(lost, precision: .twoDecimals)) in \(days) days")
        }
    }
}

/// A single used-of-capacity bar.
private struct UsageBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Theme.mint)
                .frame(width: max(6, proxy.size.width * CGFloat(fraction)))
        }
        .frame(height: 18)
        .padding(3)
        .background(Theme.well, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Up next

/// A small label over the one card that says what to do next.
private struct UpNextLabel: View {
    var text = L("Up next")

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Before the first scan: the one button that gets everything going.
private struct ScanCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            UpNextLabel()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    IllustrationView(.photo, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Find what's taking space"))
                            .font(.headline)
                        Text(L("Scans your photos and videos. Scanning only reads them."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let error = model.scanError {
                    ScanErrorView(error: error)
                }
                Button {
                    Task { await model.scanLibrary() }
                } label: {
                    if model.isScanning { SketchSpinner(size: 22) } else { Text(L("Scan My Photos")) }
                }
                .buttonStyle(.sticker)
                .disabled(model.isScanning)
            }
            .sticker(fill: Theme.mintSoft, padding: 16)
        }
    }
}

/// With "selected photos" access the app can look but can't change anything,
/// so this says so up front instead of letting a cleanup fail at its last step.
private struct LimitedAccessCard: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IllustrationView(.lock, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Cleanups need full Photos access"))
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("You shared only some photos, so SimpleShrink can show them but can't make changes. Nothing is ever changed without your OK."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(L("Allow Full Access in Settings")) { PhotoAccessSettings.open(openURL) }
                .buttonStyle(.soft)
        }
        .card(padding: 16)
    }
}

/// Where Photos access is changed: the app's own page in Settings.
enum PhotoAccessSettings {
    static func open(_ openURL: OpenURLAction) {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

/// Space from the latest cleanup still sitting in Recently Deleted. Until
/// it's emptied the cleanup isn't finished, so it comes before anything else.
private struct SpaceWaitingCard: View {
    let bytes: Int64
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            UpNextLabel(text: L("Finish your cleanup"))
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    IllustrationView(.trash, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("\(ByteFormatter.string(bytes, precision: .twoDecimals)) waiting in Recently Deleted"))
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L("Empty it in Photos to get the space back. It takes about ten seconds."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                Button(L("Show Me How")) { model.reopenGuide() }
                    .buttonStyle(.sticker)
                Text(L("Already emptied it? With iCloud Photos set to Optimize iPhone Storage, part of this was only in iCloud, so less comes back to this iPhone."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L("Hide This Reminder")) { withAnimation(.snappy.motionSafe) { model.dismissSpaceWaiting() } }
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 32)
            }
            .sticker(fill: Theme.mintSoft, padding: 16)
        }
    }
}

/// The tool that frees the most for this album right now, free ones first.
private struct BestNextCard: View {
    let method: CleanupMethod
    let onPaywall: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            UpNextLabel(text: L("Best next step"))
            MethodLink(method: method, onPaywall: onPaywall) {
                HStack(spacing: 14) {
                    IllustrationView(method.illustration, size: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(method.title).font(.headline)
                            if method.isPro && purchases.requiresPro { ProTag() }
                        }
                        Text(PhotoToolsSection.subtitle(for: method, model: model))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    if let bytes = model.saving(for: method), bytes > 0 {
                        Text("\u{2212}" + ByteFormatter.string(bytes, precision: .twoDecimals))
                            .font(.metric(.headline))
                            .monospacedDigit()
                            .foregroundStyle(Theme.accent)
                    }
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .foregroundStyle(.primary)
                .sticker(fill: Theme.mintSoft, padding: 16)
                .contentShape(Rectangle())
            }
        }
    }
}

/// Opens a cleanup method: its tool, its guide, or the paywall when it needs Pro.
private struct MethodLink<Label: View>: View {
    let method: CleanupMethod
    let onPaywall: () -> Void
    @ViewBuilder var label: Label
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases
    @Environment(\.openURL) private var openURL
    @State private var needsFullAccess = false

    var body: some View {
        if model.photoAccess == .limited, method.guide == nil {
            // Every photo tool ends in a change, and changes need full access.
            // Said here, before the paywall and before any review.
            Button { needsFullAccess = true } label: { label }
                .buttonStyle(.plain)
                .alert(L("Allow full Photos access first"), isPresented: $needsFullAccess) {
                    Button(L("Open Settings")) { PhotoAccessSettings.open(openURL) }
                    Button(L("Not Now"), role: .cancel) {}
                } message: {
                    Text(L("You shared only some photos, so SimpleShrink can't make changes yet. In Settings, set Photos to Full Access. Nothing is changed without your OK."))
                }
        } else if method.isPro && purchases.requiresPro {
            Button(action: onPaywall) { label }
                .buttonStyle(.plain)
        } else if let guide = method.guide {
            Button { model.open(guide) } label: { label }
                .buttonStyle(.plain)
        } else {
            NavigationLink { destination } label: { label }
                .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var destination: some View {
        switch method {
        case .shrinkVideos: VideosView()
        case .photoCleanup: PhotoCleanupView()
        case .duplicates: JunkReviewView()
        case .livePhotos: LivePhotoStillsView()
        case .screenshots: ScreenshotResaveView()
        case .swipe: SwipeCleanView()
        case .bursts: BurstPicksView()
        case .chatAttachments: EmptyView()
        }
    }
}

/// What they picked in onboarding, as a checklist that opens each tool, in
/// `PlanOrder`: the free fix that frees the most leads ("start here"), Pro
/// picks follow and open the paywall when tapped. Done ones sink to the bottom.
private struct PlanCard: View {
    let picks: [CleanupMethod]
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases
    @State private var showingPaywall = false

    var body: some View {
        let rows = ordered
        let next = rows.first { !isDone($0) }
        VStack(alignment: .leading, spacing: 10) {
            UpNextLabel()
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Your plan"))
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(next == nil && rows.allSatisfy(isDone) ? L("all done, nice") : L("from your picks"))
                        .font(.hand(16))
                        .foregroundStyle(Theme.accent)
                }
                ForEach(rows) { method in
                    MethodLink(method: method, onPaywall: { showingPaywall = true }) {
                        PlanRow(method: method, bytes: model.saving(for: method), isDone: isDone(method),
                                isLocked: isLocked(method), isNext: method == next)
                    }
                    .disabled(isDone(method))
                }
            }
            .sticker(padding: 16)
        }
        .fullScreenCover(isPresented: $showingPaywall) {
            PaywallFlow(context: PaywallContext(proBytes: model.proSaving))
                .environment(purchases)
                .tint(Theme.accent)
        }
    }

    private func isLocked(_ method: CleanupMethod) -> Bool {
        method.isPro && purchases.requiresPro
    }

    /// Measured, with nothing left to free. Guides can't be measured, so they stay open.
    /// Photo tools that need the junk pass wait until that pass is finished, so a
    /// first empty interim report doesn't strike them through as "done".
    private func isDone(_ method: CleanupMethod) -> Bool {
        switch method {
        case .photoCleanup, .duplicates, .swipe:
            guard model.junkAnalysisFinished else { return false }
        default: break
        }
        return model.saving(for: method) == 0
    }

    /// `PlanOrder`, with anything already done moved to the end.
    private var ordered: [CleanupMethod] {
        let planned = model.planOrder(picks, hasPro: !purchases.requiresPro)
        return planned.filter { !isDone($0) } + planned.filter(isDone)
    }
}

private struct PlanRow: View {
    let method: CleanupMethod
    let bytes: Int64?
    let isDone: Bool
    let isLocked: Bool
    let isNext: Bool

    var body: some View {
        HStack(spacing: 12) {
            InkCheck(isOn: isDone, size: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(method.title)
                        .font(.headline)
                        .strikethrough(isDone, color: .secondary)
                    if isLocked { ProTag() }
                }
                Text(status)
                    .font(isNext ? Font.hand(16) : .caption)
                    .foregroundStyle(isNext ? Theme.accent : Color.secondary)
            }
            Spacer(minLength: 8)
            if let bytes, bytes > 0 {
                Text("\u{2212}" + ByteFormatter.string(bytes, precision: .twoDecimals))
                    .font(.metric(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(isLocked ? Theme.ink : Theme.accent)
            }
            if !isDone {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.primary)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(isNext ? Theme.mintSoft : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var status: String {
        if isDone { return L("done") }
        if isNext { return L("start here") }
        return method.pitch
    }
}

// MARK: - Lists

/// Every photo and video tool as one grouped list, biggest saving first,
/// with the album itself at the top. Pro tools open the paywall until unlocked.
private struct PhotoToolsSection: View {
    let onPaywall: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: L("Photos & videos"))
                Spacer(minLength: 8)
                Button {
                    Task { await model.scanLibrary() }
                } label: {
                    if model.isScanning {
                        SketchSpinner(size: 16)
                    } else {
                        Label(L("Scan Again"), systemImage: "arrow.clockwise")
                            .font(.footnote.weight(.semibold))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 32)
                .disabled(model.isScanning)
            }
            if let error = model.scanError {
                ScanErrorView(error: error)
            }
            GroupedList {
                if let scan = model.libraryScan {
                    Button { model.showLibrary(group: nil) } label: {
                        ListRow(
                            illustration: .photo,
                            title: L("Your library"),
                            subtitle: L("\(scan.total.count.formatted()) items · \(ScanSource.title(for: model.photoAccess))"),
                            trailing: ByteFormatter.string(scan.total.bytes, precision: .twoDecimals),
                            trailingIsSaving: false
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L("Shows every item in the Library, biggest first."))
                }
                ForEach(methods) { method in
                    ListDivider()
                    MethodLink(method: method, onPaywall: onPaywall) {
                        ListRow(
                            illustration: method.illustration,
                            title: method.title,
                            subtitle: Self.subtitle(for: method, model: model),
                            trailing: figure(for: method),
                            isPro: method.isPro && purchases.requiresPro
                        )
                    }
                }
                ListDivider()
                Button {
                    model.isSelecting = true
                    model.showLibrary(group: nil)
                } label: {
                    ListRow(illustration: .trash, title: L("Pick what to delete"),
                            subtitle: L("Review it on a receipt before anything goes"), trailing: nil)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// The album tools with something to work on, biggest saving first.
    private var methods: [CleanupMethod] {
        Self.available(model).sorted { (model.saving(for: $0) ?? -1) > (model.saving(for: $1) ?? -1) }
    }

    /// The photo-checking tools always show, so they can run their first check.
    static func available(_ model: AppModel) -> [CleanupMethod] {
        [CleanupMethod.photoCleanup, .swipe, .shrinkVideos, .livePhotos, .screenshots, .duplicates, .bursts].filter { method in
            switch method {
            case .livePhotos: !model.convertibleLivePhotos.isEmpty
            case .screenshots: !model.resavableScreenshots.isEmpty
            case .shrinkVideos: !model.shrinkableVideos.isEmpty
            case .bursts: !model.bursts.isEmpty
            case .photoCleanup, .swipe, .duplicates: true
            case .chatAttachments: false
            }
        }
    }

    /// Home's suggestion when there's no plan: the first tool in plan order
    /// (free fixes first) with something to free.
    static func best(_ model: AppModel, hasPro: Bool) -> CleanupMethod? {
        model.planOrder(available(model), hasPro: hasPro).first { (model.saving(for: $0) ?? 0) > 0 }
    }

    static func subtitle(for method: CleanupMethod, model: AppModel) -> String {
        switch method {
        case .livePhotos:
            let count = (model.suggestedLivePhotos ?? model.convertibleLivePhotos).count
            return count == 1 ? L("1 Live Photo, keep the still") : L("\(count) Live Photos, keep the still")
        case .screenshots:
            let count = model.resavableScreenshots.count
            return count == 1 ? L("1 screenshot, same look, far smaller") : L("\(count) screenshots, same look, far smaller")
        case .shrinkVideos:
            let count = model.shrinkableVideos.count
            return count == 1 ? L("1 video, compress or trim") : L("\(count) videos, compress or trim")
        case .bursts:
            let count = model.bursts.count
            return count == 1 ? L("1 burst, keep the best shot") : L("\(count) bursts, keep the best shot")
        case .duplicates:
            guard let report = model.junkReport else { return L("Copies, blurry shots, old screenshots") }
            if report.isEmpty { return L("Nothing found right now") }
            return report.suggestedCount == 1 ? L("1 photo to review, best copies kept") : L("\(report.suggestedCount) photos to review, best copies kept")
        case .photoCleanup:
            guard let plan = model.photoCleanupPlan else { return method.pitch }
            if plan.isEmpty { return L("Nothing to clean right now") }
            return L("\(plan.stillCount + plan.remove.count) photos in one tap, best copies kept")
        case .swipe:
            guard let candidates = model.swipeCandidates else { return method.pitch }
            let count = candidates.count
            if count == 0 { return L("Nothing to swipe right now") }
            return count == 1 ? L("1 likely delete, one at a time") : L("\(count) likely deletes, one at a time")
        case .chatAttachments:
            return method.pitch
        }
    }

    private func figure(for method: CleanupMethod) -> String? {
        guard let bytes = model.saving(for: method), bytes > 0 else { return nil }
        return "\u{2212}" + ByteFormatter.string(bytes, precision: .twoDecimals)
    }
}

/// Files and other apps: space the app can point to but can't clear from Photos.
private struct MoreSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L("Files & other apps"))
            GroupedList {
                NavigationLink {
                    FilesCleanupView()
                } label: {
                    ListRow(illustration: .stackLarge, title: L("Clean up a folder"), subtitle: filesSubtitle, trailing: nil)
                }
                .buttonStyle(.plain)
                ForEach(OtherAppGuide.allCases) { guide in
                    ListDivider()
                    Button { model.open(guide) } label: {
                        ListRow(illustration: guide.illustration, title: guide.title, subtitle: guide.subtitle, trailing: nil)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var filesSubtitle: String {
        guard let scan = model.folderScan else { return L("Big files, copies and old downloads") }
        return "\(scan.folderName): \(scan.files.count == 1 ? L("1 file") : L("\(scan.files.count) files")), \(ByteFormatter.string(scan.totalBytes, precision: .twoDecimals))"
    }
}

private struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }
}

/// Rows in one quiet card with hairlines between them, like a Settings list.
private struct GroupedList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .card(padding: 0)
    }
}

private struct ListDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
            .padding(.leading, 64)
    }
}

/// One compact row: a small drawing, a title and a line, an optional figure.
private struct ListRow: View {
    let illustration: Illustration
    let title: String
    let subtitle: String
    let trailing: String?
    var trailingIsSaving = true
    var isPro = false

    var body: some View {
        HStack(spacing: 12) {
            IllustrationView(illustration, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    if isPro { ProTag() }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.metric(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(trailingIsSaving ? Theme.accent : Color.secondary)
            }
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The safety promise, kept short at the bottom.
private struct SafetyFootnote: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text(L("SimpleShrink reads your photos, your free space and a folder you pick. Nothing changes without your OK. Your photos, files and storage readings stay on your iPhone."))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }
}

#Preview {
    NavigationStack { HomeView() }
        .environment(AppModel.preview())
        .environment(PurchaseStore(defaults: UserDefaults(suiteName: "preview")!))
}
