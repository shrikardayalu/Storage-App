import SwiftUI
import StorageCore

struct TourStep {
    let target: String
    let title: String
    let message: String
}

enum FeatureTour: String, CaseIterable {
    case home, videos, photoCleanup, duplicates, livePhotos, screenshots, swipe, bursts, files, library

    var storageKey: String { "tour.v1.\(rawValue)" }

    var steps: [TourStep] {
        switch self {
        case .home:
            return [
                TourStep(target: "storage", title: L("Your space at a glance"), message: L("See how much space is free on your iPhone. Your cleanup results appear here too.")),
                TourStep(target: "next", title: L("Start here"), message: L("Scan your library or follow your suggested plan. Open a method for a quick guide before you begin.")),
                TourStep(target: "more", title: L("Find your way around"), message: L("More ways to clean are here. Library lets you browse and pick items yourself; Settings has your preferences. Tap the question mark to replay a tour."))
            ]
        case .swipe:
            return [
                TourStep(target: "header", title: L("One photo at a time"), message: L("We suggest photos you may not need. Photos stored in iCloud can take a moment to download.")),
                TourStep(target: "items", title: L("Left to delete, right to keep"), message: L("Swipe the photo or use the buttons below. Left adds it to your delete pile; right keeps it.")),
                TourStep(target: "controls", title: L("You have the final say"), message: L("Undo takes back a swipe. Nothing is deleted until you tap Delete Photos and confirm. If a photo cannot load, skip it without keeping or deleting it."))
            ]
        case .photoCleanup:
            return [
                TourStep(target: "header", title: L("A cleanup plan for you"), message: L("Review the suggested Live Photos, extra copies and junk. Favorites, edited photos, people, pets, scenery, receipts and documents are left alone.")),
                TourStep(target: "items", title: L("Check what's included"), message: L("The summary shows exactly what will change. You can leave old screenshots out with their switch. Use the individual methods to pick photos yourself.")),
                confirmation(L("Clean up when you're ready"), L("Tap Clean up and confirm. Replaced or removed originals go to Recently Deleted. Follow the guide afterwards to free the space."))
            ]
        case .videos:
            return [scope(L("All includes every eligible video. Select starts empty so you choose which ones. This switch controls what the bottom button acts on.")),
                TourStep(target: "quality", title: L("Smart picks the quality"), message: L("Smart chooses a quality for each video. Choose another preset to set it yourself, or tap a video to trim it and adjust its quality. Press and hold to play.")),
                confirmation(L("Shrink after you review"), L("Check the estimated saving, then tap Shrink and confirm. Smaller copies are made first; originals go to Recently Deleted. Keep the app open while it works."))]
        case .duplicates:
            return [scope(L("All includes the suggested photos. Select starts empty so you choose which ones. This switch controls what the bottom button acts on.")),
                TourStep(target: "items", title: L("Keep the copy you like"), message: L("Browse Everything, Duplicates and Junk. The best duplicate stays; tap another shot to change the keeper. Press and hold to look closely. In Select, tick the groups or photos to remove.")),
                confirmation(L("Review, then remove"), L("The bottom button shows what you chose. Nothing changes until you confirm. Removed photos go to Recently Deleted for 30 days."))]
        case .livePhotos:
            return [scope(L("All includes the suggested Live Photos. Select starts empty so you choose which ones. This switch controls what the bottom button acts on.")),
                TourStep(target: "items", title: L("Keep the photo, lose the motion"), message: L("All uses the photos suggested for stills. Select lets you pick from every Live Photo. Press and hold to play one before deciding.")),
                confirmation(L("Make stills when you're ready"), L("The still keeps its date, location, favorite and albums. Only the original Live version goes to Recently Deleted after you confirm."))]
        case .screenshots:
            return [scope(L("All includes every PNG screenshot. Select starts empty so you choose which ones. This switch controls what the bottom button acts on.")),
                TourStep(target: "items", title: L("Same screenshot, smaller file"), message: L("Review the screenshots and estimated saving. In Select, tap the ones to re-save. Press and hold for a closer look.")),
                confirmation(L("Re-save after you review"), L("Smaller copies are made first. After you confirm, the original PNGs go to Recently Deleted. Follow the guide to finish freeing the space."))]
        case .bursts:
            return [scope(L("All includes every burst. Select starts empty so you choose which ones. This switch controls what the bottom button acts on.")),
                TourStep(target: "items", title: L("Pick your favorite shot"), message: L("Tap the shot you want to keep in each burst. Press and hold to browse it full size. In Select, tick only the bursts you want to clean.")),
                confirmation(L("Keep the best, clear the rest"), L("Check the bottom button and confirm. Your keeper stays; the other shots go to Recently Deleted for 30 days."))]
        case .files:
            return [
                TourStep(target: "header", title: L("Choose one folder"), message: L("Pick a folder in Files. SimpleShrink can only review the folder you allow.")),
                TourStep(target: "items", title: L("Review the files"), message: L("Look through large files, duplicates and old downloads. Extra duplicate copies start selected; check every file you want to delete.")),
                confirmation(L("File deletion is permanent"), L("Review the selection carefully before confirming. Files deleted here cannot be recovered through Photos' Recently Deleted."))]
        case .library:
            return [
                TourStep(target: "items", title: L("Browse your library"), message: L("Items are listed biggest first. Tap a group to filter; tap a photo or video to preview it.")),
                TourStep(target: "select", title: L("Pick what to delete"), message: L("Tap Select, then choose items. You can change your mind before reviewing the receipt.")),
                confirmation(L("Review your receipt"), L("The selection bar opens a receipt. Check it before confirming any deletion. Removed photos wait in Recently Deleted for 30 days."))]
        }
    }

    private func scope(_ message: String) -> TourStep {
        TourStep(target: "scope", title: L("All or Select?"), message: message)
    }

    private func confirmation(_ title: String, _ message: String) -> TourStep {
        TourStep(target: "action", title: title, message: message)
    }
}


// MARK: - Anchors

private struct TourAnchors: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func tourTarget(_ name: String) -> some View {
        id("tour.\(name)").anchorPreference(key: TourAnchors.self, value: .bounds) { [name: $0] }
    }

    func featureTour(_ tour: FeatureTour, enabled: Bool = true) -> some View {
        modifier(FeatureTourModifier(tour: tour, enabled: enabled))
    }
}

/// Starts the surrounding screen's tour again. Nil while the tour can't run.
/// Home has no navigation bar, so it places its own question mark with this.
private struct ReplayTourKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var replayTour: (() -> Void)? {
        get { self[ReplayTourKey.self] }
        set { self[ReplayTourKey.self] = newValue }
    }
}

// MARK: - Tour

/// Runs a screen's tour the first time it opens, and again from its question mark.
private struct FeatureTourModifier: ViewModifier {
    let tour: FeatureTour
    let enabled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage private var seen: Bool
    @State private var step: Int?
    @AccessibilityFocusState private var focused: Bool

    init(tour: FeatureTour, enabled: Bool) {
        self.tour = tour
        self.enabled = enabled
        _seen = AppStorage(wrappedValue: false, tour.storageKey)
    }

    func body(content: Content) -> some View {
        ScrollViewReader { scroll in
            content
                .environment(\.replayTour, enabled ? { go(0) } : nil)
                .accessibilityHidden(step != nil)
                .overlayPreferenceValue(TourAnchors.self) { anchors in
                    GeometryReader { geometry in
                        if let step {
                            let target = anchors[tour.steps[step].target]
                                .flatMap { Self.spotlight(geometry[$0], in: geometry.size) }
                            TourOverlay(
                                tour: tour, index: step, target: target,
                                size: geometry.size,
                                focused: $focused, go: go, finish: finish
                            )
                            .transition(.opacity)
                        }
                    }
                }
                .toolbar {
                    if tour != .home {
                        ToolbarItem(placement: .topBarTrailing) { help }
                    }
                }
                .task(id: enabled) {
                    guard enabled, !seen, ScreenshotRoute.current == nil else { return }
                    // Home's first tour follows onboarding, while Home is still drawing
                    // itself in: starting before that ends lit up cards that were
                    // still sliding into place, and the spotlight jumped after them.
                    let wait = tour == .home ? DrawIn.duration + 0.4 : 0.6
                    do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                    guard !Task.isCancelled else { return }
                    go(0)
                }
                .onChange(of: enabled) { _, active in if !active { step = nil } }
                .onChange(of: step) { _, index in
                    guard let index else { return }
                    // Only as far as it takes to bring the target into view. Centering
                    // every target scrolled the page on every step, even when the
                    // target was already on screen, and the spotlight chased it.
                    let id = "tour.\(tour.steps[index].target)"
                    if reduceMotion { scroll.scrollTo(id) }
                    else { withAnimation(.smooth(duration: 0.45)) { scroll.scrollTo(id) } }
                    focused = true
                }
        }
    }

    /// The part of a target to light up: what's on screen of it, and at most
    /// part of the screen's height, so the tip always has room beside it.
    private static func spotlight(_ rect: CGRect, in size: CGSize) -> CGRect? {
        let clipped = rect.intersection(CGRect(origin: .zero, size: size))
        guard !clipped.isNull, clipped.height >= 20 else { return nil }
        let height = min(clipped.height, max(180, size.height * 0.4))
        // Whole points, so a scroll of a fraction of a point doesn't restart the spotlight's move.
        return CGRect(x: clipped.minX, y: clipped.minY, width: clipped.width, height: height)
            .insetBy(dx: -6, dy: -6).integral
    }

    private var help: some View {
        Button { go(0) } label: {
            Image(systemName: "questionmark.circle")
                .font(.title3)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(L("Show this screen's tour"))
        .disabled(!enabled)
    }

    private func go(_ index: Int) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.88)) {
            step = index
        }
    }

    private func finish() {
        seen = true
        withAnimation(.easeOut(duration: 0.25)) { step = nil }
    }
}

// MARK: - Overlay

/// The dimmed page with a hole over the target, a hand-drawn ink ring around
/// it, an arrow from the tip, and the tip itself. When the step changes the
/// hole glides to the next target and the ring is drawn again around it; while
/// the page scrolls the hole follows on a spring instead of jumping.
private struct TourOverlay: View {
    let tour: FeatureTour
    let index: Int
    /// The area to light up, or nil when the target isn't on screen.
    let target: CGRect?
    let size: CGSize
    let focused: AccessibilityFocusState<Bool>.Binding
    let go: (Int) -> Void
    let finish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the hole is drawn. Follows `target` on a spring.
    @State private var hole: CGRect = .zero
    /// How far the ring and arrow are drawn for this step, 0 to 1.
    @State private var ink: CGFloat = 0
    @State private var tipAtBottom = true
    @State private var tipHeight: CGFloat = 0

    /// Space between the tip and the screen edge.
    private static let margin: CGFloat = 16

    private var glide: Animation? {
        reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.86)
    }

    var body: some View {
        let instruction = tour.steps[index]
        ZStack {
            SpotlightShape(hole: hole)
                .fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture {} // Spotlight taps must never trigger a cleanup.
                .accessibilityHidden(true)

            BoilPoseReader { pose in
                TourInk(hole: hole, tipEdge: tipEdge, tipAtBottom: tipAtBottom, progress: ink,
                        pose: pose, seed: UInt64(index) &* 13 &+ UInt64(tour.rawValue.count))
                    .stroke(Theme.mint, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                    .shadow(color: .black.opacity(0.35), radius: 0, x: -1, y: 1.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            tip(instruction)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: TipHeight.self, value: proxy.size.height)
                    }
                }
                .onPreferenceChange(TipHeight.self) { height in
                    if tipHeight == 0 || reduceMotion { tipHeight = height }
                    else { withAnimation(glide) { tipHeight = height } }
                }
                .padding(Self.margin)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: tipAtBottom ? .bottom : .top)
        }
        .onAppear {
            hole = target ?? CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0)
            tipAtBottom = Self.prefersBottom(for: target, in: size, current: nil)
            redraw()
        }
        .onChange(of: target) { _, new in
            withAnimation(glide) {
                // A target that scrolled away closes the hole where it was.
                hole = new ?? CGRect(x: hole.midX, y: hole.midY, width: 0, height: 0)
                // Mid-step the tip only swaps sides when the target has clearly
                // moved, so a little scrolling can't make it flip back and forth.
                tipAtBottom = Self.prefersBottom(for: new, in: size, current: tipAtBottom)
            }
        }
        .onChange(of: index) { _, _ in
            withAnimation(glide) { tipAtBottom = Self.prefersBottom(for: target, in: size, current: nil) }
            redraw()
        }
    }

    /// The y of the tip's edge that faces the target, for the arrow to start from.
    private var tipEdge: CGFloat {
        tipAtBottom ? size.height - Self.margin - tipHeight : Self.margin + tipHeight
    }

    /// Whether the tip goes at the bottom: on the side of the target with more room.
    /// With `current` set, it stays put unless the other side has clearly more.
    private static func prefersBottom(for target: CGRect?, in size: CGSize, current: Bool?) -> Bool {
        guard let target else { return current ?? true }
        let above = target.minY
        let below = size.height - target.maxY
        guard let current else { return below >= above }
        let margin = size.height * 0.15
        return current ? below + margin >= above : below > above + margin
    }

    /// Draws the ring (and arrow) again from nothing, like a pen going round the target.
    private func redraw() {
        guard !reduceMotion else { ink = 1; return }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { ink = 0 }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.75)) { ink = 1 }
        }
    }

    // MARK: The tip

    private func tip(_ instruction: TourStep) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(L("tip \(index + 1) of \(tour.steps.count)"))
                    .font(.hand(17, relativeTo: .footnote))
                    .foregroundStyle(Theme.accent)
                Spacer(minLength: 8)
                StepDots(count: tour.steps.count, current: index)
            }
            ViewThatFits(in: .vertical) {
                words(instruction)
                ScrollView { words(instruction) }
            }
            .frame(maxHeight: size.height * 0.42)
            HStack(spacing: 10) {
                Button(L("Skip tour")) { finish() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                Spacer(minLength: 4)
                if index > 0 {
                    Button(L("Back")) { go(index - 1) }
                        .buttonStyle(TourButtonStyle(filled: false))
                }
                Button(index == tour.steps.count - 1 ? L("Got it") : L("Next")) {
                    if index == tour.steps.count - 1 { finish() } else { go(index + 1) }
                }
                .buttonStyle(TourButtonStyle(filled: true))
            }
        }
        .sticker(padding: 18)
        .inksIn(duration: 0.55, seed: 21)
        .frame(maxWidth: 520)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { finish() }
    }

    /// The title and message. Each step's words cross-fade in over the last
    /// step's, in the same place, so the card doesn't jump while they change.
    private func words(_ instruction: TourStep) -> some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text(instruction.title)
                    .font(.display(22, relativeTo: .title3))
                    .boiling()
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused(focused)
                Text(instruction.message)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .id(index)
            .transition(.asymmetric(
                insertion: .opacity.combined(with: .offset(y: 6)),
                removal: .opacity
            ).motionSafe)
        }
    }
}

private struct TipHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Inked dots for the steps, the current one filled in mint.
private struct StepDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? Theme.mint : Color.clear)
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.4))
                    .frame(width: index == current ? 11 : 8, height: index == current ? 11 : 8)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7).motionSafe, value: current)
        .accessibilityHidden(true)
    }
}

/// A small sticker button: mint and inked for the main action, paper for Back.
private struct TourButtonStyle: ButtonStyle {
    let filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        let pressed = configuration.isPressed
        return configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(filled ? Color(hex: 0x1A1A17) : Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(shape.fill(filled ? Theme.mint : Theme.surface))
            .overlay(shape.strokeBorder(filled ? Color(hex: 0x1A1A17) : Theme.ink, lineWidth: 1.6))
            .background(shape.fill(Theme.ink).offset(x: pressed ? 0 : -2, y: pressed ? 0 : 3))
            .offset(x: pressed ? -2 : 0, y: pressed ? 3 : 0)
            .animation(.snappy(duration: 0.12).motionSafe, value: pressed)
    }
}

// MARK: - Shapes

/// The whole page with a rounded hole cut out. The hole animates, so moving
/// it between targets is a glide rather than a jump.
private struct SpotlightShape: Shape {
    var hole: CGRect

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(hole.origin.x, hole.origin.y), .init(hole.size.width, hole.size.height)) }
        set {
            hole = CGRect(x: newValue.first.first, y: newValue.first.second,
                          width: max(0, newValue.second.first), height: max(0, newValue.second.second))
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        guard hole.width > 1, hole.height > 1 else { return path }
        let radius = min(18, hole.width / 2, hole.height / 2)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        return path
    }
}

/// A wobbly ink ring around the hole, drawn round once per step, and a curved
/// arrow from the tip to it. Everything it's placed by animates, so the ink
/// rides along with the hole and the tip as they move.
private struct TourInk: Shape {
    var hole: CGRect
    var tipEdge: CGFloat
    let tipAtBottom: Bool
    var progress: CGFloat
    let pose: Int
    let seed: UInt64

    var animatableData: AnimatablePair<AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>>,
                                       AnimatablePair<CGFloat, CGFloat>> {
        get {
            .init(.init(.init(hole.origin.x, hole.origin.y), .init(hole.size.width, hole.size.height)),
                  .init(tipEdge, progress))
        }
        set {
            let frame = newValue.first
            hole = CGRect(x: frame.first.first, y: frame.first.second,
                          width: max(0, frame.second.first), height: max(0, frame.second.second))
            tipEdge = newValue.second.first
            progress = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard hole.width > 24, hole.height > 24, progress > 0 else { return Path() }
        var path = Path()
        // The ring first, then the arrow once the pen has nearly gone round.
        let ring = Sketch.box(hole.insetBy(dx: -3, dy: -3), radius: 18, wobble: 1.5, seed: seed &+ 3)
        path.addPath(ring.trimmedPath(from: 0, to: sketchStep(progress, start: 0, length: 0.7)))

        let gap = tipAtBottom ? tipEdge - hole.maxY : hole.minY - tipEdge
        if gap > 56 {
            let x = min(max(hole.midX + (hole.midX < rect.midX ? 34 : -34), 40), rect.width - 40)
            let start = CGPoint(x: x, y: tipAtBottom ? tipEdge - 10 : tipEdge + 10)
            let end = CGPoint(x: hole.midX + (x - hole.midX) * 0.35, y: tipAtBottom ? hole.maxY + 10 : hole.minY - 10)
            let bend: CGFloat = (tipAtBottom == (x > hole.midX)) ? 18 : -18
            let arrow = Sketch.arrow(from: start, to: end, bend: bend, seed: seed &+ 7)
            path.addPath(arrow.trimmedPath(from: 0, to: sketchStep(progress, start: 0.55, length: 0.45)))
        }
        return Sketch.boil(path, pose: pose, amount: 0.7)
    }
}
