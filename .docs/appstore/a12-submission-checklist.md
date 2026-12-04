# A12: App Store submission checklist (Seedkeep 1.0.0, build 57)

Written 2026-12-04 from a read-only audit of both repos and the live site.
App Store Connect is the authority on where each field lives; if a field sits
on a different page, follow the page. Plan: `.docs/ai/plans/2026-11-20-release-55.md`,
task A12. Owner checklist: umbrella `.docs/ai/phases/2026-11-20-v1-plan.md`, section 6.

The build to submit for iPhone and iPad is **1.0.0 (57)**. It credits the climate
data and rebuilds the ZIP table (`.docs/ai/plans/2026-12-04-climate-data-57.md`).
Build 56 is not submitted. A Mac build must come from the same source (build 57
or later), because builds 55 and 56 carry the old climate table without the credit.

Dates: Mac decision **Dec 10**, code freeze **Dec 14**, submit **Dec 17**
(earlier if part 1 is done), press Release **by Dec 30**.

## Part 1: Before you submit (blocks submission)

1. **Build-57 device checks** (section 6). Nothing is recorded yet. The
   build-55 and build-56 checks were never recorded either, so do them all once,
   on build 57. If a device already saved a home ZIP, open Settings → Home
   location and tap Save if it is available, so it picks up the new ZIP data:
   - [ ] Upgrade check: on a device that saved home ZIP 96848 under build 56,
         Home location offers Save. After tapping it, Save turns grey. Then,
         with notifications allowed, at least one weather warning switched on
         and at least one active planting, Settings → Notifications → Weather
         watch refreshes the forecast without an error and does not say
         "Nothing planted to watch over" (tap Refresh forecast if needed).
   - [ ] Settings → Data sources and Home location (with a ZIP entered) both
         show "Not the official USDA Plant Hardiness Zone Map."
   - [ ] Apple Weather credit: with a saved home ZIP and network, switch on a
         weather warning. Settings → Notifications → Weather watch shows the
         Apple Weather mark (not the words "Apple Weather"), the note and
         "Other data sources", which opens Apple's page. Then open a seed whose
         detail shows a planting window: one from a packet scan that filled in
         growing info such as frost tolerance or days to maturity (imported,
         hand-typed and name-only scans have none). The same credit sits under
         its planting window. Check light and dark appearance.
   - [ ] Upgrade over build 55 keeps the data; relaunch keeps data and photos.
   - [ ] Fresh install opens the iCloud garden with no sign-in.
   - [ ] Add a seed by scan with a photo; it reaches the other device.
   - [ ] Edit and delete a seed; both changes reach the other device.
   - [ ] Seeds opens on iPhone and iPad (and Mac, if the Mac ships).
   - [ ] Smoke pass: Garden, Journal, Today, Windows, Random, Settings;
         Library and Add Seed on iPad.
   - [ ] Import your real seed sheet, saved as CSV with its headers unchanged.
         In the preview, New + Updated + Skipped + Errors equals the sheet's
         rows, and every column not imported is named. Spot-check 10 rows,
         then relaunch.
2. **Mac decision by Dec 10.** The fallback fires unless a Mac build 57 or
   later is uploaded, processed and installable from TestFlight by Dec 10 (a Mac
   build 55 or 56 does not count: both carry the old climate table). The
   archive check refuses a Mac build whose climate files differ from the
   committed ones. macOS is not in the App Store Connect record yet, so
   adding it is only the first step. Either:
   - [ ] add macOS (My Apps → Seedkeep → "+" → macOS; check it reads 1.0.0),
         then a Mac build 57 upload, Mac checks, Mac icon approval and six Mac
         screenshots follow, each with its own go-ahead; or
   - [ ] take the fallback: iPhone and iPad only, Mac in 1.0.1. Then the
         description drops the Mac (`.docs/launch.md` says which lines), and
         the website needs an edit and a redeploy, because it names the Mac on
         the home, support and privacy pages.
3. - [x] **Climate data terms.** Settled in build 57: the zones come from
         PRISM / Oregon State University data with the credit and the
         not-the-official-map disclaimer its terms ask for, and the coordinates
         come from the Census Bureau. Details are in
         `Seedkeep/Resources/Climate/SOURCES.md`.
4. - [ ] **Privacy-policy delete steps.** Check the iCloud delete path on a
         real iPhone (Settings → [your name] → iCloud → storage → Seedkeep) and
         on the Mac if it ships. Report what the labels say now; the live
         policy already publishes these steps.
5. - [ ] **Old in-app purchases.** In App Store Connect → Monetization,
         report whether any IAP or subscription from the server era still
         exists. Leave it alone; 1.0 ships with none.
6. - [ ] **Agreements.** Business → Agreements: the Free Apps agreement is
         active and nothing waits for acceptance.
7. - [x] **Apple Weather attribution.** Fixed in build 57 (owner decision
         2026-12-04, plan `.docs/ai/plans/2026-12-04-weather-attribution-57.md`).
         A planting window refined by the forecast (Seed detail, Add planting
         event) and Settings → Notifications → Weather watch show the Apple
         Weather mark, a note that Seedkeep modifies the data, and an "Other
         data sources" link to Apple's page. Notifications keep their text;
         the credit is in the app. Checked on the simulator; the device check
         is in item 1.

## Part 2: Once for the app (shared by iPhone, iPad and Mac)

- [ ] **App Privacy:** "Data Not Collected" (your decision of 2026-10-22,
      rechecked 2026-11-19), or the conservative reading that declares Photos
      and Coarse Location. The reasoning is in
      `.docs/ai/app-store-submission-notes.md`. Privacy policy URL:
      `https://seedkeep.app/privacy`.
- [ ] **Pricing:** Free. **Availability:** United States only.
- [ ] **Content rights:** Yes, the app contains third-party content: PRISM /
      Oregon State University zone data, Census ZIP data, NOAA-based frost-date
      estimates and Apple Weather. The sources and terms are in
      `Seedkeep/Resources/Climate/SOURCES.md`.
- [ ] **Age rating:** answer the questionnaire; the result should be **4+**.
      There is no user-generated content, chat, web browsing, gambling or
      ads.
- [ ] **Category:** primary Lifestyle, secondary Reference.

## Part 3: For the iOS version (and again for the macOS version, if it ships)

Text from `.docs/launch.md`, approved 2026-11-22:

- [ ] **Subtitle:** `Seed inventory & garden plan`
- [ ] **Promotional text:** the line under "Promotional text" in `launch.md`
- [ ] **Description:** the block under "Description" in `launch.md` (with
      the Mac lines changed if the fallback is taken)
- [ ] **Keywords:** `seed,seeds,garden,planner,inventory,packets,vegetable,journal,beds,spreadsheet,planting,frost,csv`
- [ ] **Support URL:** `https://seedkeep.app/support`.
      **Marketing URL:** `https://seedkeep.app`
- [ ] **Copyright:** `© 2026 Taylor Finklea`
- [ ] **Screenshots**, in order 01–06, from
      `build/appstore-screenshots/`: `iphone/` (1320×2868) in the 6.9-inch
      iPhone slot, and `ipad/` (2752×2064, landscape) in the 13-inch iPad slot.
      Check the media manager accepts both sets.
- [ ] **Build:** select by number, never "the latest": **57** for iOS, and
      for macOS the exact Mac build (57 or later) that passed its Mac checks. Confirm it is
      processed and shows no "Missing Compliance". Build 57 declares
      `ITSAppUsesNonExemptEncryption = false`, so App Store Connect should not
      ask; if it does, the reasoning is in the submission notes.
- [ ] **App Review information:**
  - Sign-in required: **No**.
  - Contact: your name, email, and a phone number in international format
    (+1 …).
  - Notes: paste the code block under "Notes for Reviewer" in
    `.docs/ai/app-store-submission-notes.md`.
  - Attachment: `.docs/appstore/seedkeep-sample-seeds.csv`.
- [ ] **Version release:** **Manually release this version.**

## Part 4: Submit and release

- [ ] Your go-ahead, then "Add for Review" and "Submit to App Review" for each
      platform being shipped. Record the date in the umbrella
      `current-state.md`.
- [ ] On a rejection: fix only what it names, run the gate again, and cut a
      new build with its own changelog entry, the same day.
- [ ] After approval, press Release on each platform by Dec 30, then check the
      App Store page installs on each device.
- [ ] After release, the website's "Coming soon to the App Store" line needs
      an App Store link and a redeploy. That step isn't in the plan yet.
