# Launch checklist

The one place that says what is done and what is left. Every other doc explains how something works; none of them keeps its own to-do list. When something here changes, change it here.

Last checked: **2026-12-03**. **Submitted for App Review on 2026-12-03** with build 61 (`0931c37`) and the four purchases in one submission. Now waiting on Apple. (An earlier tick here said it was submitted on 2026-11-20; it wasn't: only the purchases were in the draft.)

## Getting to "Submit for Review" (done)

These block submission. In order:

- [x] **1. Upload a build.**
  - [x] `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` and `APPLE_TEAM_ID` are GitHub secrets (2026-11-19). The workflow rebuilds the key file from however it was pasted.
  - [x] The TestFlight build uses Xcode 26 (`macos-26` runner) since 2026-11-20: App Store Connect rejects uploads built with an older SDK. From April 2027 it will want Xcode 27: every upload now gets an ITMS-90725 email saying so. That's a warning, not a rejection, until then.
  - [ ] The simulator app tests still run on Xcode 16 (`macos-15`). On Xcode 26, StoreKit Testing fails to start (`SKInternalErrorDomain` 3) and the purchase tests hang. Get them passing on `macos-26` before GitHub drops Xcode 16 or Apple wants Xcode 27.
  - [x] **Admin key in place** (2026-11-20). The key needs the **Admin** role: with App Manager the archive works but export fails with "Cloud signing permission error", since only Admin may create the cloud-managed distribution certificate. Revoke the first (App Manager) key once a build is up.
  - [x] First build uploaded to App Store Connect (2026-11-20, run 44746667593). New builds: GitHub → Actions → iOS → **Run workflow**.
  - [x] Build 61 (1.0.0, `0931c37`) attached to the version (2026-12-03), replacing build 46.
  - Note: when a run fails after exactly 15 minutes with the first job "cancelled", GitHub found no free `macos-26` Mac. Nothing is wrong with the code; run the workflow again.
- [x] **2. Screenshots** (seen 2026-11-19): six screenshots and one app preview under "iPhone with Dynamic Island (medium display)". Age rating re-answered for Apple's new Shared Location and Dating questions (No to both, still 4+). The China notices on the version page don't apply, since China mainland is excluded.
- [x] **3. Price and availability** (2026-11-19): Free, 174 countries and regions, everything except China mainland.
- [x] **4. Purchases** (2026-11-20): Weekly ($4.99), Annual ($24.99), Lifetime ($34.99) and the "Pro" group (English name "SimpleShrink Pro") are filled in and sit in the app's **draft submission** as Ready to Submit. There's no purchases section on the version page any more; each item's own "Add for Review" puts it in the draft. The draft goes to Apple only together with the app version (step 7).
- [x] **5. Privacy Policy URL** under App Privacy is `https://www.simpleshrink.com/privacy` (confirmed 2026-11-19).
- [ ] **6. Test the build from TestFlight on a real iPhone.** Build 46 tested 2026-11-20.
  - [x] Purchases (worked 2026-11-20): TestFlight builds use the sandbox with your own Apple ID, and nothing is charged. Buy Weekly, buy Annual, buy Lifetime, restore, cancel. Lifetime on top of Weekly must still show Manage Subscription.
  - [x] Run each cleanup once on the real library (worked 2026-11-20): delete, Swipe to clean, burst picks, Live Photos to stills, screenshots, shrink a video, trim a video, one-tap Photo Cleanup, a Files folder.
  - [x] Compare free space with Settings → General → iPhone Storage before and after.
  - [ ] Try Limited Photos access, an iCloud-only video, and large text on a small iPhone. Not tested yet; you have no iCloud library, so the iCloud-only video is left to the TestFlight friends.
  - Settings → Apple ID → Subscriptions shows SimpleShrink with no icon. That's expected for sandbox purchases before release: the icon comes from the live App Store listing.
  - [ ] Onboarding's "How did you hear about us?": Skip sends nothing; an answer shows up in TelemetryDeck (`docs/ACQUISITION_REPORTING.md`).
- [x] **7. Submit for Review** (2026-12-03): build 61 attached, version added to the draft with the purchases, submitted.

## While App Review looks at it

- [ ] Wait for Apple's answer (usually 1-3 days). Watch the email and App Store Connect → App Review.
- [ ] If it's rejected: read the message in App Review, fix, upload a new build (GitHub → Actions → iOS → Run workflow), attach it and resubmit. Answer questions in the same App Review thread.
- [ ] Once approved, do the **Launch day** list below.

## Worth doing first, but not blocking

- [x] **EU trader status** (active, checked 2026-12-31; the app is listed in Germany and France).
- [x] **TestFlight for friends.** External testing passed Beta App Review (2026-11-21) and the build is going out to testers. Ask them to try Limited Photos access, an iCloud-only video and large text (step 6), and collect what they report.
  - [ ] Build 61 (the submitted build) is in TestFlight; add it to "SimpleShrink First Testers" so the testers check their own fixes.
  - [ ] First tester report (2026-11-30): Limited and full access fine, large text fine (692-photo library, no iCloud videos). Fixed in build 61 (in TestFlight and the submitted build), not yet checked by the testers: Swipe to clean cards stuck on a spinner (quick thumbnail first, Skip after 5 s), squished captions under the action buttons at large text, Library tab unclear, Live Photos wording, Pro hard to find, Lifetime unexplained, and a time-left estimate for video shrinking (about 1 min per video). Ask the testers to check these on build 61.

- [ ] **Release timing.** The version is set to release automatically after approval. Switch to "Manually release" if you want to choose the launch day (and email the waitlist the same day).
- [ ] **Have someone qualified read `/privacy` and `/terms`.** They match the code but aren't legal advice. They name no legal entity and no governing law, on purpose.
- [ ] **Update Next.js.** The site runs 16.4.2; a moderate advisory (GHSA-mfr8-8qww-v76h) is fixed in later versions. The site doesn't use the affected feature combination in any obvious way, but update anyway.
- [x] **Other App Store localizations** (2026-12-04). All 13 are on version 1.0.1 in App Store Connect: name, subtitle, keywords, description, promotional text and URLs, checked after reload. They go live with the next build, which needs version 1.0.1 (already set in `project.yml`).
  - [x] 1.0.1 prepared in App Store Connect (2027-01-01): build 67 attached, What's New in all 15 localizations, German listing added, Korean and Arabic listings switched from English to native text, reviewer notes updated for Lifetime on the paywall.
  - [ ] Try build 67 from TestFlight on an iPhone (paywall, Home, Arabic), then press Add for Review and submit 1.0.1.
- [x] **Header and search results assets** uploaded (2026-11-20): `marketing/aso/creative/out/header.png` (3840 x 1646) and `search.png` (3840 x 2560), rendered by `node marketing/aso/creative/render.mjs` (add `--guides` to see Apple's safe areas). Checked in App Store Connect's Device Preview on iPhone and iPad. They show on iOS 27 and later.

## Launch day

- [ ] In Vercel, set `NEXT_PUBLIC_APP_STORE_URL` (and `NEXT_PUBLIC_APP_STORE_PROVIDER_TOKEN` for per-page install attribution), then redeploy. Every waitlist form becomes an App Store button.
- [ ] Set `NEXT_PUBLIC_HIDE_TODO_BANNERS=1` if any owner note still shows on the site.
- [ ] Email the waitlist (the n8n data table `storage_app_waitlist`). Nothing sends this yet; it needs a one-off n8n workflow or an export.
- [ ] Update the carousels' call to action in `marketing/carousels/brand.json`.

## Search (any time)

- [x] Google Search Console: `simpleshrink.com` added as a property (2026-11-16).
- [x] Sitemap `https://www.simpleshrink.com/sitemap.xml` submitted in Search Console, read with 22 pages (2026-11-19).
- [ ] Bing Webmaster Tools: import from Search Console, submit the same sitemap.
- [x] gum installed in WSL, with `automation/gsc.sh` to call it (2026-11-16).
- [x] Google OAuth client (Desktop app) created and stored in gum, consent screen in production (2026-11-19).
- [x] gum signed in to Search Console with the property owner's account, read-only scope; `gsc.sh sites/query/inspect` verified (2026-11-19).
- Note: "Page with redirect" for `http://` and non-www addresses in Search Console is expected (they 308 to `https://www.`), not an error.
- [ ] In the Claude app, open Scheduled → "SimpleShrink SEO run", confirm the model is Opus 5.5, and press **Run now** once to see a run end to end.

## Done

**Apple account and App Store Connect**

- [x] Enrolled in the Developer Program (2026-11-15). Paid and Free Apps agreements, bank account and W-9 are active.
- [x] App record created: "SimpleShrink: Storage Cleaner", bundle ID `com.simpleshrink.app`, SKU `simpleshrink-ios`, Apple ID 6835211985.
- [x] Subtitle, categories (Utilities, Photo & Video), age rating 4+, content rights, Apple's standard license.
- [x] Promotional text, description, keywords, Support URL, Marketing URL, copyright.
- [x] App Review contact details and notes; no sign-in required.
- [x] App Privacy: Product Interaction and Other Data Types, for Analytics, not linked to identity.
- [x] Subscription group "Pro" with two subscriptions, and the Pro Lifetime purchase, created.

**App**

- [x] Whole-library scan; changes only approved items (Test Mode removed 2026-11-11).
- [x] Paywall on, StoreKit 2 purchases, restore, Manage Subscription, Lifetime in Settings → Pro.
- [x] Terms, Privacy and Support links point at `https://www.simpleshrink.com`.
- [x] Privacy manifest, export-compliance flag, version 1.0.0, iPhone only, iOS 17+.
- [x] No wording claims to clean caches, boost RAM or clear system junk.
- [x] CI green on `main` at `3ebf68e` (2026-11-16): safety check, core tests, build, app tests, unsigned `.ipa`.
- [x] Two code audits (2026-11-04 and 2026-11-14); details in `docs/LAUNCH_AUDIT.md`.

**Website and systems**

- [x] Live at `https://www.simpleshrink.com`. The apex and the old vercel.app address redirect to it.
- [x] `/privacy`, `/terms`, `/support`, `/pricing`, the sitemap, the RSS feed and `/llms.txt` all load; `/support` shows the support email.
- [x] Waitlist works end to end on the live site: form → n8n webhook → data table (tested 2026-11-16, test row removed).
- [x] All six comparison pages are published.
- [x] SEO engine: skill, backlog, log, a build-enforced pace of 5 new guides a week, and a scheduled run four days a week.

## Story shorts

Story first, light SimpleShrink plug only at the very end (callback twist by default). How to make one: `.claude/skills/explainer-short/SKILL.md`. Each short gets a folder in `marketing/shorts/`. Tick one when its final cut is rendered.

- [x] Cairo Geniza (`marketing/shorts/cairo-geniza/`, 2026-11-24)
- [x] Smithsonian storage (`marketing/shorts/smithsonian-storage/`)
- [x] **Vivian Maier.** A nanny shot about 100,000 street photos, many never developed; they turned up in an auctioned storage locker. Callback: the photos we never look at either. *Final cut rendered 2026-11-27 (`marketing/shorts/vivian-maier/vivian-v2-final.mp4`); ready to post.*
- [x] **Squirrel nuts.** Squirrels fake-bury nuts and remember most of them; the oaks come from the ones they never come back for. Callback: forgotten files just sit there and don't grow into anything. *Final cut rendered 2026-11-27 with the Charon narration (`marketing/shorts/squirrel-nuts/squirrel-v2-final.mp4`, checks pass); ready to post.*
- [ ] **Muybridge's galloping horse (1878).** A bet, 12 cameras in a row, the first burst shot. Callback: burst picks ("your phone takes 40 every time you hold the button").
- [x] **Voyager Golden Record.** 116 images to show aliens all of Earth. Callback: "you have 116 photos of one brunch." *Final cut rendered 2026-11-30 with the Charon narration, hook C (the censored couple) (`marketing/shorts/voyager-golden-record/voyager-v2-final.mp4`, 82 s); ready to post.*
- [x] **The Collyer brothers.** NYC hoarders, 100+ tons of stuff, booby-trapped tunnels; one trap killed Langley, and blind Homer starved waiting for him. Callback: Langley saved every page for a day that never came; your phone saves photos for "someday". *Final cut rendered 2026-11-27 with the Charon narration (`marketing/shorts/collyer-brothers/collyer-v2-final.mp4`, checks pass); ready to post.*
- [ ] **BBC wiping Doctor Who.** Tapes reused to save shelf space; fans still hunt the lost episodes. Twist: deleting the *wrong* things hurts, so you approve every change.
- [ ] **Squirrels forget most of their nuts.** The forgotten ones become forests. Callback: forgotten files don't grow into anything.
- [ ] **Packrat middens.** Junk piles preserved in packrat urine for 50,000 years; scientists read them like time capsules.
- [ ] **Kodak's 1975 digital camera, shelved.** The first photo took 23 seconds to save. Callback: 4,000 screenshots now.
- [ ] **Winchester Mystery House.** 38 years of nonstop building, stairs into ceilings. Callback: storage that only grows.
- [ ] **The Library of Alexandria didn't burn in a day.** It faded from neglect and budget cuts. Myth-buster hook.
- [x] **Svalbard seed vault.** The world's seed backup flooded in 2017. What's actually worth backing up. *Final cut rendered 2026-11-29 with the Charon narration (`marketing/shorts/svalbard-seed-vault/svalbard-v3-final.mp4`, checks pass); ready to post.*
- [ ] **Vatican Apostolic Archive.** About 85 km of shelves, sealed for centuries. "What's in there?" mystery.

## Where things are

| What | Where |
| --- | --- |
| What to paste into App Store Connect | `docs/APP_STORE.md` |
| Prices and the free/Pro split | `docs/PRICING.md` |
| How people found the app (survey) | `docs/ACQUISITION_REPORTING.md` |
| App Store keywords and screenshots | `marketing/aso/README.md` |
| SEO engine | `automation/README.md` |
| How the app was built, step by step (history) | `docs/BUILD_PLAN.md` |
| What the two audits found and fixed (history) | `docs/LAUNCH_AUDIT.md` |
