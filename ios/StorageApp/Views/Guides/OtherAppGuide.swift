import Foundation
import SwiftUI
import UIKit
import StorageCore

/// Things only the person can clear: other apps' data and Settings pages iOS
/// keeps the app out of. Each guide walks through the steps, then measures
/// free space against the reading taken when it opened (Build Plan step 10).
///
/// Steps follow iOS 17 to 26 and WhatsApp 25, and still need checking on a
/// phone (Build Plan step 10). When an update moves a button, change it here;
/// `GuidesAndResultsTests` checks every guide still has steps and drawings.
enum OtherAppGuide: String, CaseIterable, Identifiable {
    case whatsapp, messages, offloadApps, safari, downloads

    var id: String { rawValue }

    /// iOS 18 moved each app's settings under Settings → Apps.
    static var appsInSettings: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 18, minorVersion: 0, patchVersion: 0))
    }

    /// "Settings → Apps → Safari", or "Settings → Safari" on iOS 17.
    static func settingsPath(for app: String) -> String {
        appsInSettings ? L("Settings \u{2192} Apps \u{2192} \(app)") : L("Settings \u{2192} \(app)")
    }

    static let iPhoneStoragePath = L("Settings \u{2192} General \u{2192} iPhone Storage")

    /// Where the guide's Open button goes.
    enum Destination {
        case whatsapp
        /// SimpleShrink's own page in Settings: apps can't open any other page.
        case settings

        var label: String {
            switch self {
            case .whatsapp: L("Open WhatsApp")
            case .settings: L("Open Settings")
            }
        }

        var url: URL? {
            switch self {
            case .whatsapp: URL(string: "whatsapp://")
            case .settings: URL(string: UIApplication.openSettingsURLString)
            }
        }

        /// Said under the button, so landing on the wrong page isn't a surprise.
        var hint: String? {
            switch self {
            case .whatsapp: nil
            case .settings: L("Settings opens on SimpleShrink's own page. Tap Back at the top left to reach the rest of Settings.")
            }
        }
    }

    struct Step {
        let title: String
        let note: String
        let scene: [SceneMark]
        /// Something that can't be undone, shown in red.
        var warning: String? = nil
        /// Shows the guide's Open button on this step.
        var opens = false
    }

    var title: String {
        switch self {
        case .whatsapp: "WhatsApp"
        case .messages: L("Messages")
        case .offloadApps: L("Offload unused apps")
        case .safari: "Safari"
        case .downloads: L("Downloaded shows and music")
        }
    }

    /// The line on Home.
    var subtitle: String {
        switch self {
        case .whatsapp: L("Big videos and photos people sent you")
        case .messages: L("Large attachments, and keeping 1 year")
        case .offloadApps: L("Apps you don't use, data kept")
        case .safari: L("History and website data")
        case .downloads: L("TV, Music and streaming downloads")
        }
    }

    var illustration: Illustration {
        switch self {
        case .whatsapp: .phoneSparkle
        case .messages: .screenshot
        case .offloadApps: .stackLarge
        case .safari: .umbrella
        case .downloads: .video
        }
    }

    var destination: Destination {
        self == .whatsapp ? .whatsapp : .settings
    }

    /// The first page: what this frees, and why SimpleShrink can't do it itself.
    var intro: String {
        switch self {
        case .whatsapp:
            L("WhatsApp keeps every video, photo and voice note from your chats, and big group chats add up fast. iOS keeps other apps' files locked away, so SimpleShrink can't clear them, but WhatsApp shows you exactly what's big.")
        case .messages:
            L("Videos and photos in your texts stay on your iPhone for as long as the messages do. Only you can clear them, from Settings.")
        case .offloadApps:
            L("Offloading removes an app but keeps its documents and data. Its icon stays, and tapping it downloads the app again, right where you left off. iOS hides other apps from SimpleShrink, so this is done in Settings.")
        case .safari:
            L("Safari keeps websites' saved files so pages load faster. Clearing them frees space, but signs you out of websites.")
        case .downloads:
            L("Shows, films, songs and podcasts you downloaded to watch or listen offline can take gigabytes. You can stream them again any time.")
        }
    }

    var steps: [Step] {
        switch self {
        case .whatsapp: Self.whatsappSteps
        case .messages: Self.messagesSteps
        case .offloadApps: Self.offloadSteps
        case .safari: Self.safariSteps
        case .downloads: Self.downloadSteps
        }
    }

    /// On the measure page when nothing came back yet.
    var notBackHint: String {
        switch self {
        case .whatsapp: L("WhatsApp deletes right away. If the number hasn't moved, the items may still be selected but not deleted: open Manage Storage again and check the chat's size went down.")
        case .messages: L("If you deleted whole conversations, they wait in Messages' Recently Deleted for up to 30 days. Empty it there, then measure again.")
        case .offloadApps: L("iOS can take a minute to finish offloading. Look for a small cloud next to the app's name on your Home Screen, then measure again.")
        case .safari: L("Website data is often small. If the number hasn't moved much, Safari wasn't using much space.")
        case .downloads: L("Some apps take a moment to remove downloads. Check the app's size in iPhone Storage went down, then measure again.")
        }
    }

    // MARK: Steps

    private static let whatsappGreen = Color(hex: 0x25D366)

    private static var whatsappSteps: [Step] {
        [
            Step(
                title: L("Open WhatsApp"),
                note: L("Then tap Settings at the bottom right."),
                scene: OtherAppScenes.homeScreen(app: "WhatsApp", color: whatsappGreen, note: L("then tap Settings"), seed: 700),
                opens: true
            ),
            Step(
                title: L("Tap Storage and Data"),
                note: L("Then Manage Storage at the top. WhatsApp adds up every chat, which can take a few seconds."),
                scene: OtherAppScenes.list(L("Settings"), rows: [
                    .init(L("Account")), .init(L("Privacy")), .init(L("Chats")), .init(L("Notifications")), .init(L("Storage and Data")),
                ], target: 4, note: L("then Manage Storage"), seed: 720)
            ),
            Step(
                title: L("Start with the biggest"),
                note: L("\u{201C}Larger than 5 MB\u{201D} is at the top, and your chats are below, biggest first. Tap one to see what's in it."),
                scene: OtherAppScenes.list(L("Manage Storage"), rows: [
                    .init(L("Larger than 5 MB"), .text(L("1.4 GB"))),
                    .init(L("Forwarded many\ntimes"), .text(L("310 MB"))),
                    .init(L("Family"), .text(L("2.2 GB"))),
                    .init(L("Football group"), .text(L("960 MB"))),
                    .init(L("Sam"), .text(L("140 MB"))),
                ], target: 0, note: L("biggest first"), seed: 740)
            ),
            Step(
                title: L("Select, pick, Delete"),
                note: L("Tap Select, pick the videos and photos you don't need (or Select All), then tap Delete. Media is sorted newest first; tap the sort button to see the largest first."),
                scene: OtherAppScenes.list(L("Larger than 5 MB"), rows: [
                    .init(L("Video, 3:12"), .check), .init(L("Video, 0:48"), .check), .init(L("Photo"), .none),
                    .init(L("Video, 1:05"), .check), .init(L("Delete Items"), .none, color: Theme.tomatoInk),
                ], target: 4, note: L("gone right away"), seed: 760),
                warning: L("WhatsApp deletes these straight away. There's no Recently Deleted to get them back.")
            ),
            Step(
                title: L("Stop it filling up again"),
                note: L("In Settings \u{2192} Storage and Data, set Media Auto-Download to Wi-Fi or No for videos. And in Settings \u{2192} Chats, turning off Save to Photos stops a second copy of everything landing in your Photos library."),
                scene: OtherAppScenes.list(L("Chats"), rows: [
                    .init(L("Chat Backup")), .init(L("Save to Photos"), .toggle(on: false)), .init(L("Keep chats\narchived"), .toggle(on: true)),
                ], target: 1, note: L("one copy is enough"), seed: 780)
            ),
        ]
    }

    private static var messagesSteps: [Step] {
        [
            Step(
                title: L("Open iPhone Storage"),
                note: L("Go to \(iPhoneStoragePath) and wait for the list to fill in. Then tap Messages."),
                scene: OtherAppScenes.list(L("iPhone Storage"), rows: [
                    .init(L("Photos"), .text(L("38 GB"))), .init(L("Messages"), .text(L("6.2 GB"))), .init("WhatsApp", .text(L("4.1 GB"))), .init(L("Music"), .text(L("2.0 GB"))),
                ], target: 1, note: L("tap Messages"), seed: 800),
                opens: true
            ),
            Step(
                title: L("Review Large Attachments"),
                note: L("It lists every video, photo and file in your texts, biggest first. Tap Edit to pick several."),
                scene: OtherAppScenes.list(L("Messages"), rows: [
                    .init(L("Review Large\nAttachments")), .init(L("Top Conversations")), .init(L("Photos"), .text(L("2.4 GB"))), .init(L("Videos"), .text(L("3.1 GB"))),
                ], target: 0, note: L("biggest first"), seed: 820)
            ),
            Step(
                title: L("Swipe left, Delete"),
                note: L("Swipe left on anything you don't need, or tap Edit, pick several, and tap the trash. The message stays in the chat; only the attachment goes."),
                scene: OtherAppScenes.list(L("Large Attachments"), rows: [
                    .init(L("IMG_2041.MOV"), .swipeDelete), .init(L("IMG_1877.MOV"), .text(L("188 MB"))), .init(L("Holiday.zip"), .text(L("96 MB"))),
                ], target: 0, note: L("one swipe each"), seed: 840)
            ),
            Step(
                title: L("Keep Messages: 1 Year"),
                note: L("Go to \(settingsPath(for: L("Messages"))) \u{2192} Keep Messages and pick 1 Year. iOS then deletes texts and attachments older than a year, now and from then on."),
                scene: OtherAppScenes.list(L("Keep Messages"), rows: [
                    .init(L("30 Days"), .none), .init(L("1 Year"), .check), .init(L("Forever"), .none),
                ], target: 1, note: L("older texts are erased"), noteColor: Theme.tomatoInk, seed: 860),
                warning: L("iOS asks to delete older messages. That erases every text and attachment over a year old, for good. With Messages in iCloud on, they're erased on your other devices too.")
            ),
            Step(
                title: L("Empty Messages' Recently Deleted"),
                note: L("Whole conversations you delete wait here for up to 30 days. In Messages, tap Edit or Filters at the top left, then Recently Deleted, then Delete All."),
                scene: OtherAppScenes.list(L("Messages"), rows: [
                    .init(L("All Messages")), .init(L("Known Senders")), .init(L("Unknown Senders")), .init(L("Recently Deleted")),
                ], target: 3, note: L("only if you deleted chats"), seed: 880)
            ),
        ]
    }

    private static var offloadSteps: [Step] {
        [
            Step(
                title: L("Open iPhone Storage"),
                note: L("Go to \(iPhoneStoragePath) and wait for the list to fill in."),
                scene: OtherAppScenes.list(L("iPhone Storage"), rows: [
                    .init(L("Offload Unused\nApps"), .text(L("Enable"), Theme.accent)), .init(L("Game"), .text(L("3.4 GB"))), .init(L("Video Editor"), .text(L("1.9 GB"))), .init(L("Airline"), .text(L("620 MB"))),
                ], target: 0, note: L("save 4.2 GB"), seed: 900),
                opens: true
            ),
            Step(
                title: L("Enable Offload Unused Apps"),
                note: L("If it's suggested, tap Enable. From then on, iOS offloads apps you haven't used in a while when space runs low. It's also in \(settingsPath(for: L("App Store")))."),
                scene: OtherAppScenes.list(L("App Store"), rows: [
                    .init(L("Automatic\nDownloads")), .init(L("App Updates"), .toggle(on: true)), .init(L("Offload Unused\nApps"), .toggle(on: true)),
                ], target: 2, note: L("your data stays"), seed: 920)
            ),
            Step(
                title: L("Or offload one app"),
                note: L("Tap a big app you rarely use in the iPhone Storage list, then Offload App, and confirm. Its documents and data stay; it downloads again when you tap its icon."),
                scene: OtherAppScenes.list(L("Game"), rows: [
                    .init(L("App Size"), .text(L("3.1 GB"))), .init(L("Documents & Data"), .text(L("300 MB"))), .init(L("Offload App"), .none, color: Theme.accent), .init(L("Delete App"), .none, color: Theme.tomatoInk),
                ], target: 2, note: L("not Delete App"), seed: 940)
            ),
        ]
    }

    private static var safariSteps: [Step] {
        [
            Step(
                title: L("Open Safari's settings"),
                note: L("Go to \(settingsPath(for: "Safari"))."),
                scene: OtherAppScenes.list(appsInSettings ? L("Apps") : L("Settings"), rows: [
                    .init(L("Messages")), .init(L("Music")), .init(L("Photos")), .init("Safari"),
                ], target: 3, note: L("tap Safari"), seed: 1000),
                opens: true
            ),
            Step(
                title: L("Clear History and Website Data"),
                note: L("It's near the bottom. Pick All History and tap Clear History. Your bookmarks and Reading List stay."),
                scene: OtherAppScenes.list("Safari", rows: [
                    .init(L("Search Engine")), .init(L("Passwords")), .init(L("Clear History and\nWebsite Data"), .none, color: Theme.accent), .init(L("Advanced")),
                ], target: 2, note: L("signs you out of sites"), noteColor: Theme.tomatoInk, seed: 1020),
                warning: L("This signs you out of websites. If Safari syncs with iCloud, your history is cleared on your other devices too.")
            ),
            Step(
                title: L("Or keep your history"),
                note: L("Tap Advanced \u{2192} Website Data instead. It lists each site's data, biggest first: swipe left to delete one, or tap Remove All Website Data."),
                scene: OtherAppScenes.list(L("Website Data"), rows: [
                    .init(L("news-site.com"), .swipeDelete), .init(L("video-site.com"), .text(L("84 MB"))), .init(L("maps-site.com"), .text(L("31 MB"))), .init(L("Remove All"), .none, color: Theme.tomatoInk),
                ], target: 3, note: L("history stays"), seed: 1040)
            ),
        ]
    }

    private static var downloadSteps: [Step] {
        [
            Step(
                title: L("See which apps have downloads"),
                note: L("Go to \(iPhoneStoragePath). TV, Music, Podcasts and streaming apps near the top usually have downloads in them."),
                scene: OtherAppScenes.list(L("iPhone Storage"), rows: [
                    .init(L("TV"), .text(L("4.2 GB"))), .init(L("Streaming app"), .text(L("3.1 GB"))), .init(L("Music"), .text(L("2.8 GB"))), .init(L("Podcasts"), .text(L("900 MB"))),
                ], target: 0, note: L("look for downloads"), seed: 1100),
                opens: true
            ),
            Step(
                title: L("TV and Music: swipe to delete"),
                note: L("Tap TV or Music in that list. Under the app's size, downloaded shows, albums and songs are listed. Swipe left on one and tap Delete, or tap Edit to remove several."),
                scene: OtherAppScenes.list(L("TV"), rows: [
                    .init(L("A Show, Season 1"), .swipeDelete), .init(L("A Film"), .text(L("2.1 GB"))), .init(L("Another Show"), .text(L("880 MB"))),
                ], target: 0, note: L("stream it again any time"), seed: 1120)
            ),
            Step(
                title: L("Let Music tidy itself"),
                note: L("In \(settingsPath(for: L("Music"))), turn on Optimize Storage. When space runs low, iOS removes songs you haven't played in a while."),
                scene: OtherAppScenes.list(L("Music"), rows: [
                    .init(L("Downloads")), .init(L("Optimize Storage"), .toggle(on: true)), .init(L("Automatic\nDownloads"), .toggle(on: false)),
                ], target: 1, note: L("only songs you don't play"), seed: 1140)
            ),
            Step(
                title: L("Streaming apps keep their own"),
                note: L("Apps like Netflix, Spotify and Prime Video keep downloads inside the app. Open the app's Downloads page and delete there, or look for a \u{201C}remove all downloads\u{201D} option in its settings."),
                scene: OtherAppScenes.list(L("Downloads"), rows: [
                    .init(L("Episode 4"), .swipeDelete), .init(L("Episode 5"), .text(L("410 MB"))), .init(L("A Film"), .text(L("1.6 GB"))),
                ], target: 0, note: L("inside each app"), seed: 1160)
            ),
        ]
    }
}
