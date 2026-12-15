import StorageCore
import SwiftUI
import UIKit

/// Free: the photos most likely worth deleting (extra copies, blurry and
/// black shots, receipts, documents, old screenshots), one at a time.
/// Swipe left to delete, right to keep, with undo. Nothing is deleted while
/// swiping: the left swipes are collected and removed together at the end,
/// so iOS asks once, and they wait in Recently Deleted for 30 days.
///
/// Pro's Photo Cleanup does the same photos in one tap; this is the by-hand version.
struct SwipeCleanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layoutDirection) private var layoutDirection
    /// Asked on the way out when photos are swiped away but not deleted yet.
    @State private var leaving = false
    @State private var photos = SwipePhotoStore()

    @State private var queue: [SwipeCandidate] = []
    @State private var position = 0
    /// What each swipe decided, newest last, for undo.
    @State private var decisions: [Decision] = []
    @State private var drag: CGSize = .zero
    @State private var loaded = false
    @State private var confirming = false
    @State private var error: PhotoChangeError?

    private var current: SwipeCandidate? { queue.indices.contains(position) ? queue[position] : nil }
    private var toDelete: [SwipeCandidate] { decisions.filter { $0.delete == true }.map { $0.candidate } }
    private var kept: [MediaItem.ID] { decisions.filter { $0.delete == false }.map(\.candidate.id) }
    private var deleteBytes: Int64 { toDelete.reduce(0) { $0 + $1.item.currentBytes } }

    var body: some View {
        VStack(spacing: 0) {
            header.tourTarget("header")
            if !loaded {
                Spacer()
                PhotoAnalysisLoader(caption: L("Finding photos you probably don't need, on this iPhone."))
                    .padding(.horizontal, 20)
                Spacer()
            } else if let current {
                Spacer(minLength: 8)
                card(current)
                    .id(current.id)
                    .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .opacity).motionSafe)
                Spacer(minLength: 8)
                controls.tourTarget("controls")
            } else {
                Spacer()
                EmptyStateView(
                    illustration: .shieldCheck,
                    title: queue.isEmpty ? L("Nothing to swipe") : L("All caught up"),
                    message: queue.isEmpty
                        ? L("No likely deletes in your library right now.")
                        : (toDelete.isEmpty ? L("You kept everything. Nothing will be deleted.") : L("Delete what you swiped left on below, or undo any of it first."))
                )
                .padding(.horizontal, 20)
                if !decisions.isEmpty {
                    Button(L("Undo last")) { undo() }
                        .font(.subheadline.weight(.semibold))
                        .padding(.top, 12)
                }
                Spacer()
            }
            if let error {
                Text(error.localizedDescription)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.tomatoInk)
                    .padding(.horizontal, 20)
            }
        }
        .background(PaperBackground())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        // Leaving used to drop every left swipe without a word. With photos
        // swiped away, Back asks what to do with them first.
        .navigationBarBackButtonHidden(!toDelete.isEmpty)
        .toolbar {
            if !toDelete.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        leaving = true
                    } label: {
                        Label(L("Back"), systemImage: "chevron.backward")
                    }
                    .disabled(model.isChanging)
                    .confirmationDialog(L("You swiped \(countText) away"), isPresented: $leaving, titleVisibility: .visible) {
                        Button(L("Delete \(countText)"), role: .destructive) { Task { await deleteMarked() } }
                        Button(L("Leave Without Deleting")) { dismiss() }
                        Button(L("Keep Swiping"), role: .cancel) {}
                    } message: {
                        Text(L("Nothing has been deleted yet. Deleted photos wait in Recently Deleted for 30 days."))
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !toDelete.isEmpty { deleteBar }
        }
        .overlay {
            if model.isChanging { WorkingOverlay(message: L("Deleting what you swiped away…")) }
        }
        .featureTour(.swipe, enabled: !model.isChanging)
        .confirmationDialog(
            L("Delete \(countText) from your library?"),
            isPresented: $confirming,
            titleVisibility: .visible
        ) {
            Button(L("Delete \(countText)"), role: .destructive) { Task { await deleteMarked() } }
        } message: {
            Text(L("\(ByteFormatter.string(deleteBytes, precision: .twoDecimals)). They go to Recently Deleted, where you can recover them for 30 days."))
        }
        .sensoryFeedback(.impact(weight: .light), trigger: decisions.count)
        .task { await load() }
        .task(id: previewIDs) { photos.prepare(previewIDs) }
        .onChange(of: model.swipeCandidates) { _, _ in adoptCandidatesIfStillWaiting() }
        // Photos kept on a swipe stay kept: they aren't offered again next time.
        .onDisappear { model.markSwipeKept(kept); photos.stop() }
        .onChange(of: model.junkReport) { _, _ in
            // After a delete the library is scanned again: start over on what's left.
            // While a scan is still running, the candidates handler shows what's found so far.
            guard !model.isChanging, !model.isAnalyzing, decisions.isEmpty else { return }
            Task { await load() }
        }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("left to delete, right to keep"))
                .font(.hand(20))
                .foregroundStyle(Theme.accent)
            Text(L("Swipe to clean"))
                .font(.display(32))
                .boiling()
                .accessibilityAddTraits(.isHeader)
            if loaded, !queue.isEmpty {
                Text(L("\(min(position + 1, queue.count)) of \(queue.count)"))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    /// How far a card has to travel (or be flicked) to count as a swipe.
    private static let swipeDistance: CGFloat = 60

    private func card(_ candidate: SwipeCandidate) -> some View {
        let lean = drag.width / Self.swipeDistance
        return VStack(alignment: .leading, spacing: 10) {
            SwipePhoto(preview: photos.previews[candidate.id],
                       retry: { photos.retry(candidate.id) }, skip: { decide(delete: nil) })
                .frame(maxWidth: .infinity)
                .aspectRatio(photos.previews[candidate.id]?.image != nil && candidate.item.pixelHeight > 0 ? CGFloat(candidate.item.pixelWidth) / CGFloat(candidate.item.pixelHeight) : 1, contentMode: .fit)
                .frame(maxHeight: 380)
                .overlay(alignment: .topLeading) {
                    RubberStamp(top: L("swipe"), main: L("keep"), color: Theme.accent, angle: -12)
                        .opacity(Double(max(0, lean)))
                        .padding(14)
                }
                .overlay(alignment: .topTrailing) {
                    RubberStamp(top: L("swipe"), main: L("delete"), color: Theme.tomatoInk, angle: 12)
                        .opacity(Double(max(0, -lean)))
                        .padding(14)
                }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.reason)
                        .font(.headline)
                    Text(candidate.item.creationDate.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(ByteFormatter.string(candidate.item.currentBytes, precision: .twoDecimals))
                    .font(.metric(.headline))
                    .monospacedDigit()
            }
            // The words read in the person's own direction; only the card's movement is fixed.
            .environment(\.layoutDirection, layoutDirection)
        }
        .sticker(padding: 12)
        .tourTarget("items")
        .padding(.horizontal, 20)
        .offset(x: drag.width, y: drag.height * 0.2)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag.width) / 22))
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation }
                .onEnded { value in
                    // A short drag or a quick flick is enough; the predicted end
                    // counts the flick's speed, not just how far the finger went.
                    let reach = abs(value.predictedEndTranslation.width) > abs(value.translation.width)
                        ? value.predictedEndTranslation.width : value.translation.width
                    if reach < -Self.swipeDistance {
                        decide(delete: true)
                    } else if reach > Self.swipeDistance {
                        decide(delete: false)
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7).motionSafe) { drag = .zero }
                    }
                }
        )
        // Left always deletes and right always keeps, in right-to-left languages too.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityHint(L("Use the Delete and Keep buttons below."))
        .accessibilityAction(named: L("Delete")) { decide(delete: true) }
        .accessibilityAction(named: L("Keep")) { decide(delete: false) }
    }

    private var controls: some View {
        HStack(spacing: 18) {
            CircleAction(symbol: "trash", label: L("Delete"), tint: Theme.tomatoInk) { decide(delete: true) }
                .disabled(!canDecide)
            CircleAction(symbol: "arrow.uturn.backward", label: L("Undo"), tint: Theme.ink, small: true) { undo() }
                .disabled(decisions.isEmpty)
                .opacity(decisions.isEmpty ? 0.35 : 1)
            CircleAction(symbol: "heart", label: L("Keep"), tint: Theme.accent) { decide(delete: false) }
                .disabled(!canDecide)
        }
        .environment(\.layoutDirection, .leftToRight)
        .padding(.bottom, 14)
    }

    private var deleteBar: some View {
        VStack(spacing: 6) {
            Button(L("Delete \(countText) · \(ByteFormatter.string(deleteBytes, precision: .twoDecimals))")) { confirming = true }
                .buttonStyle(.stickerDestructive)
                .disabled(model.isChanging)
            Text(L("Nothing is deleted until you tap this. Undo any swipe first."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(.bar)
    }

    private var countText: String {
        toDelete.count == 1 ? L("1 Photo") : L("\(toDelete.count) Photos")
    }

    // MARK: Actions

    private func load() async {
        await model.findJunk()
        // Someone already started swiping the photos found so far. Leave their place.
        guard decisions.isEmpty, position == 0 else {
            adoptCandidatesIfStillWaiting()
            loaded = true
            return
        }
        let candidates = model.swipeCandidates ?? []
        // Leave out anything the safety check won't let the app touch, such as a photo that's gone since the scan.
        var blocked: Set<MediaItem.ID> = []
        if !candidates.isEmpty, case .success(let check) = await model.albumCheck(Set(candidates.map(\.id))) {
            blocked = check.missing
        }
        // The card already on screen stays first; anything new goes after what's there.
        let fresh = candidates.filter { !blocked.contains($0.id) }
        let freshIDs = Set(fresh.map(\.id))
        let staying = queue.filter { freshIDs.contains($0.id) }
        let stayingIDs = Set(staying.map(\.id))
        queue = staying + fresh.filter { !stayingIDs.contains($0.id) }
        drag = .zero
        loaded = true
    }

    /// Shows the deck as soon as the first photos are found, instead of waiting
    /// for the whole library. Later finds go on the end, so the card on screen never changes.
    private func adoptCandidatesIfStillWaiting() {
        guard let candidates = model.swipeCandidates else { return }
        let inDeck = Set(queue.map(\.id))
        let added = candidates.filter { !inDeck.contains($0.id) }
        guard !added.isEmpty || !loaded else { return }
        queue.append(contentsOf: added)
        loaded = true
    }

    private var previewIDs: [String] {
        guard !queue.isEmpty else { return [] }
        return queue[max(0, position - 1)..<min(queue.count, position + 4)].map(\.id)
    }

    private var canDecide: Bool {
        current.flatMap { photos.previews[$0.id]?.image } != nil
    }

    private func decide(delete: Bool?) {
        guard let current, delete == nil || canDecide else { return }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8).motionSafe) {
            drag = .zero
            decisions.append(Decision(candidate: current, delete: delete))
            position += 1
        }
    }

    private func undo() {
        guard !decisions.isEmpty else { return }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8).motionSafe) {
            decisions.removeLast()
            position = max(0, position - 1)
            drag = .zero
        }
    }

    private func deleteMarked() async {
        let remove = Set(toDelete.map(\.id))
        let keepers = Set(toDelete.compactMap(\.keeper))
        guard !remove.isEmpty else { return }
        model.markSwipeKept(kept)
        if let failure = await model.removeJunk(remove, keeping: keepers) {
            error = failure
        } else {
            error = nil
            decisions = []
            position = 0
            queue = []
            await load()
        }
    }
}

/// One swipe: which photo, and whether it goes.
private struct Decision: Equatable {
    let candidate: SwipeCandidate
    /// nil means skipped: never persisted as kept or submitted for deletion.
    let delete: Bool?
}

/// A big copy of one photo for the swipe card.
private struct SwipePhoto: View {
    let preview: SwipePhotoStore.Preview?
    let retry: () -> Void
    let skip: () -> Void
    @State private var slow = false

    var body: some View {
        ZStack {
            Theme.well
            if let image = preview?.image {
                Image(uiImage: image).resizable().scaledToFit()
                    .accessibilityLabel(L("Photo to review"))
            } else {
                VStack(spacing: 12) {
                    if preview?.failed == true {
                        Image(systemName: "icloud.slash").font(.title2)
                        Text(L("Couldn't load this photo")).font(.headline)
                        Text(L("It may be in iCloud. Check your connection and try again, or skip it for now."))
                            .font(.caption).multilineTextAlignment(.center)
                        HStack(spacing: 20) {
                            Button(L("Try again"), action: retry)
                            Button(L("Skip photo"), action: skip)
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                    } else {
                        SketchSpinner(size: 22)
                        Text(preview?.progress == nil ? L("Loading photo…") : L("Downloading from iCloud…"))
                            .font(.caption)
                        if let progress = preview?.progress {
                            ProgressView(value: progress).frame(maxWidth: 140)
                        }
                        // Never stuck on a spinner: after a few seconds, a way past it.
                        if slow {
                            Button(L("Skip photo"), action: skip)
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                        }
                    }
                }
                .padding(16)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ink.opacity(0.8), lineWidth: 1.25))
        .task {
            // The card is rebuilt for each photo (it has the photo's id), so this restarts per photo.
            try? await Task.sleep(for: .seconds(5))
            slow = true
        }
    }
}

/// A round button under the swipe card.
private struct CircleAction: View {
    let symbol: String
    let label: String
    let tint: Color
    var small = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(small ? .body.weight(.bold) : .title2.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: small ? 48 : 66, height: small ? 48 : 66)
                .background(Theme.surface, in: Circle())
                .overlay(Circle().strokeBorder(Theme.ink.opacity(0.85), lineWidth: 1.6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview {
    NavigationStack { SwipeCleanView() }
        .environment(AppModel.preview())
}
