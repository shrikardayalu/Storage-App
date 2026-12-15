import StorageCore
import StoreKit
import SwiftUI
import UIKit

/// The safety promise, Photos access, the cleanup guide, debug readings, and version.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(PurchaseStore.self) private var purchases
    @Environment(\.openURL) private var openURL
    @State private var showingPaywall = false
    @AppStorage(RecentlyDeletedGuideView.showStepsKey) private var showGuideSteps = true

    @AppStorage(AppearanceSetting.storageKey) private var appearanceRaw = AppearanceSetting.system.rawValue

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    IllustrationView(.shieldCheck, size: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("Nothing changes without your OK"))
                            .font(.headline)
                        Text(L("SimpleShrink reads your photo library and your free space. It changes only the items you approve on a review screen. Your photos, files and storage readings stay on your iPhone."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent(L("Photos access"), value: photoAccessText)
                if model.photoAccess == .limited {
                    Button(L("Change Selected Photos")) {
                        Task {
                            await LimitedPhotoPicker.present()
                            await model.scanLibrary()
                        }
                    }
                }
                if model.photoAccess == .limited || model.photoAccess == .denied,
                   let url = URL(string: UIApplication.openSettingsURLString) {
                    Button(L("Change Access in Settings")) { openURL(url) }
                }
            } header: {
                Text(L("Photos"))
            } footer: {
                Text(photoFooter)
            }

            Section {
                Picker(L("Appearance"), selection: $appearanceRaw) {
                    ForEach(AppearanceSetting.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel(L("Appearance"))
            } header: {
                Text(L("Appearance"))
            } footer: {
                Text(L("System matches your iPhone. Light and Dark stay put whatever your iPhone is set to."))
            }

            Section {
                Toggle(L("Step-by-Step Guide"), isOn: $showGuideSteps)
            } header: {
                Text(L("After a Cleanup"))
            } footer: {
                Text(showGuideSteps
                     ? L("Walks you through emptying Recently Deleted one step at a time.")
                     : L("Shows a one-page summary instead. The full steps are still one tap away."))
            }

            if PaywallConfig.isEnabled {
                ProSection(showingPaywall: $showingPaywall)
            }

            #if DEBUG
            StorageHistoryDebugSection()
            Section {
                Button(L("Show Onboarding Again")) {
                    UserDefaults.standard.set(false, forKey: OnboardingAnswers.completedKey)
                }
            } footer: {
                Text(L("Debug builds only. Onboarding opens over the app straight away."))
            }
            #endif

            Section(L("About")) {
                LabeledContent(L("Version"), value: AppInfo.versionString)
                Link(L("Support"), destination: PaywallConfig.supportURL)
                Link(destination: PaywallConfig.supportEmailURL) {
                    LabeledContent(L("Email"), value: PaywallConfig.supportEmail)
                }
                Link(L("Privacy Policy"), destination: PaywallConfig.privacyURL)
                Link(L("Terms of Use"), destination: PaywallConfig.termsURL)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(L("Settings"))
        .fullScreenCover(isPresented: $showingPaywall) {
            PaywallFlow()
        }
        .task { await model.refreshPhotoAccess() }
    }

    private var photoAccessText: String {
        switch model.photoAccess {
        case .notDetermined: L("Not asked yet")
        case .granted: L("Full")
        case .limited: L("Selected photos")
        case .denied: L("Not allowed")
        }
    }

    private var photoFooter: String {
        switch model.photoAccess {
        case .limited:
            L("With selected-photos access, SimpleShrink sees only the photos you picked and can't make changes. Allow full access to clean up your whole library.")
        default:
            L("With full access, SimpleShrink scans your whole library. Nothing is changed until you approve it on a review screen.")
        }
    }
}

/// Pro status, the way into the paywall, restore, and managing the
/// subscription. Only shown while the paywall is enabled.
private struct ProSection: View {
    @Environment(PurchaseStore.self) private var purchases
    @Binding var showingPaywall: Bool
    @State private var showingManage = false
    @State private var showingLifetime = false
    @State private var restoreMessage: String?

    var body: some View {
        Section {
            if let plan = purchases.activePlan {
                LabeledContent(L("Plan"), value: plan.title)
                // Also shown with Lifetime, so a subscription bought earlier can still be cancelled.
                if purchases.hasActiveSubscription && !purchases.isSimulated {
                    Button(L("Manage Subscription")) { showingManage = true }
                }
            } else {
                Button(L("Upgrade to Pro")) { showingPaywall = true }
            }
            // Always here, so Lifetime can be bought after the one-time offer has gone.
            if purchases.activePlan != .lifetime {
                Button {
                    showingLifetime = true
                } label: {
                    LabeledContent(L("Get Lifetime, Pay Once"), value: purchases.displayPrice(.lifetime))
                }
            }
            Button(L("Restore Purchases")) {
                Task {
                    let outcome = await purchases.restore()
                    restoreMessage = outcome.message
                }
            }
            .disabled(purchases.isPurchasing)
            #if DEBUG
            if purchases.isSimulated {
                Button(L("Reset Simulated Purchase"), role: .destructive) { purchases.resetSimulation() }
            }
            #endif
        } header: {
            Text(L("Pro"))
        } footer: {
            Text(footer)
        }
        .manageSubscriptionsSheet(isPresented: $showingManage)
        .fullScreenCover(isPresented: $showingLifetime) {
            LifetimeOfferView(isOneTimeOffer: false, onClose: { showingLifetime = false }, onPurchased: { showingLifetime = false })
                .background(PaperBackground())
                .tint(Theme.accent)
        }
        .alert(
            L("Restore Purchases"),
            isPresented: Binding(get: { restoreMessage != nil }, set: { if !$0 { restoreMessage = nil } })
        ) {
            Button(L("OK"), role: .cancel) {}
        } message: {
            Text(restoreMessage ?? "")
        }
    }

    private var footer: String {
        if purchases.isSimulated {
            return L("This build can't reach the App Store, so purchases are simulated. Nothing is charged; resetting also brings back the one-time lifetime offer.")
        }
        if purchases.activePlan == .lifetime && purchases.hasActiveSubscription {
            return L("You have Lifetime, and a subscription that still renews. Cancel it in Manage Subscription so you aren't charged again. Pro stays on either way.")
        }
if purchases.activePlan == .lifetime {
            return L("You have Lifetime: one payment, nothing renews. Every Pro tool is unlocked for good, including future ones: video shrink and trim, Live Photos to stills, screenshot re-save, bulk duplicates and junk, and one-tap Photo Cleanup.")
        }
        return L("Subscriptions renew automatically until cancelled. Cancel anytime in Manage Subscription; Pro stays on until the end of the period you paid for. Lifetime is one payment and never renews.")
    }
}

#if DEBUG
/// The last 20 saved storage readings, newest first, for checking the meter on
/// a real phone. Debug builds only; the purgeable figure isn't shown to people.
private struct StorageHistoryDebugSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            let recent = Array(model.storageHistory.snapshots.suffix(20).reversed())
            if recent.isEmpty {
                Text(L("No readings yet")).foregroundStyle(.secondary)
            }
            ForEach(recent, id: \.date) { snapshot in
                HStack {
                    Text(snapshot.date.formatted(date: .abbreviated, time: .standard))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(L("\(ByteFormatter.string(snapshot.availableBytes, precision: .twoDecimals)) free"))
                        Text(L("purgeable ~\(ByteFormatter.string(snapshot.purgeableEstimateBytes, precision: .twoDecimals))"))
                            .foregroundStyle(.secondary)
                    }
                    .monospacedDigit()
                }
                .font(.caption)
            }
        } header: {
            Text(L("Debug: Storage Readings"))
        } footer: {
            Text(L("\(model.storageHistory.snapshots.count) saved. A new reading is saved on each open, at most one per minute."))
        }
    }
}
#endif

enum AppInfo {
    static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0.0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }
}

#Preview {
    NavigationStack { SettingsView() }
        .environment(AppModel.preview())
        .environment(PurchaseStore())
}
