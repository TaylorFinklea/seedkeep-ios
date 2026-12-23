# A12: App Store submission checklist (Seedkeep 1.0.0, build 58)

Written 2026-12-04 from a read-only audit of both repos and the live site.
App Store Connect is the authority on where each field lives; if a field sits
on a different page, follow the page. Plan: `.docs/ai/plans/2026-11-20-release-55.md`,
task A12. Owner checklist: umbrella `.docs/ai/phases/2026-11-20-v1-plan.md`, section 6.
Those plans, and the top of `.docs/ai/app-store-submission-notes.md`, still name build 57,
and the plans still describe the Mac fallback. This checklist replaces them on both points.

The build to submit for iPhone, iPad and Mac is **1.0.0 (58)** (owner, 2026-12-14),
uploaded for iOS and for Mac on 2026-12-15 from the same commit. It is build 57,
which credits the climate data and rebuilds the ZIP table
(`.docs/ai/plans/2026-12-04-climate-data-57.md`), plus the watering-reminder fix and
the faster Seeds table. Builds 56 and 57 are not submitted.

Dates: the planned submission date, **Dec 17**, passed with no submission recorded
here (checked 2026-12-23). The owner sets a new date. The plan to press Release by
**Dec 30** depends on it.

## Part 1: Before you submit (blocks submission)

1. **Build-58 device checks** (section 6). Nothing is recorded yet. The
   build-55 to build-57 checks were never recorded either, so do them all once,
   on build 58. If a device already saved a home ZIP, open Settings → Home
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
   - [ ] Seeds opens on iPhone, iPad and Mac.
   - [ ] Smoke pass: Garden, Journal, Today, Windows, Random, Settings;
         Library and Add Seed on iPad.
   - [ ] Import your real seed sheet, saved as CSV with its headers unchanged.
         In the preview, New + Updated + Skipped + Errors equals the sheet's
         rows, and every column not imported is named. Spot-check 10 rows,
         then relaunch.
   - [ ] Watering reminder (new in 58). The weather comes from the saved home ZIP, so
         this works in winter with a warm, dry one:
         1. With watering reminders on, notifications allowed and an active planting,
            save a ZIP such as 96813 (Honolulu) or 00901 (San Juan).
         2. Weather watch shows "Watching for dry stretches". That means a reminder is
            scheduled; build 57 never got this far. If it says "No dry stretch in
            sight.", try another warm ZIP. The place needs highs averaging at least
            75°F and under 12 mm of rain over the past 5 days, and a forecast for today
            and the next two days under 6 mm a day and 12 mm in total. The app fetches
            the forecast at most 6 times a day.
         3. The reminder arrives at the next 8 am, device time. Only then save your real
            ZIP again; saving a cold one earlier cancels the reminder.
         Try it once: after a reminder is scheduled, a new one can be blocked for 7 days,
         and switching watering reminders off and on doesn't reset that.
2. **Mac in 1.0.** Decided 2026-12-14 (owner): the Mac ships in 1.0 and the
   fallback is not taken. iPhone and iPad wait for the Mac if it runs late.
   Mac build 58 was uploaded 2026-12-15 after passing the archive check.
   - [ ] macOS is in the App Store Connect record and reads 1.0.0.
   - [ ] Mac build 58 is processed and installs from TestFlight; Mac checks from
         item 1 pass on it (Seeds opens on the Mac, smoke pass, data on the
         other devices).
   - [ ] Six Mac screenshots (2880×1800), captured per the release plan.
3. - [x] **Climate data terms.** Settled in build 57: the zones come from
         PRISM / Oregon State University data with the credit and the
         not-the-official-map disclaimer its terms ask for, and the coordinates
         come from the Census Bureau. Details are in
         `Seedkeep/Resources/Climate/SOURCES.md`.
4. - [ ] **Privacy-policy delete steps.** Check the iCloud delete path on a
         real iPhone (Settings → [your name] → iCloud → storage → Seedkeep) and
         on the Mac. Report what the labels say now; the live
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

## Part 3: For the iOS version (and again for the macOS version)

Text from `.docs/launch.md`, approved 2026-11-22:

- [ ] **Subtitle:** `Seed inventory & garden plan`
- [ ] **Promotional text:** the line under "Promotional text" in `launch.md`
- [ ] **Description:** the block under "Description" in `launch.md`
- [ ] **Keywords:** `seed,seeds,garden,planner,inventory,packets,vegetable,journal,beds,spreadsheet,planting,frost,csv`
- [ ] **Support URL:** `https://seedkeep.app/support`.
      **Marketing URL:** `https://seedkeep.app`
- [ ] **Copyright:** `© 2026 Taylor Finklea`
- [ ] **Screenshots**, in order 01–06, from
      `build/appstore-screenshots/`: `iphone/` (1320×2868) in the 6.9-inch
      iPhone slot, and `ipad/` (2752×2064, landscape) in the 13-inch iPad slot.
      Check the media manager accepts both sets.
- [ ] **Build:** select by number, never "the latest": **58** for iOS and **58**
      for macOS. Confirm each is processed and shows no "Missing Compliance". Build 58 declares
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
      `STATUS.md`.
- [ ] On a rejection: fix only what it names, run the gate again, and cut a
      new build with its own changelog entry, the same day.
- [ ] After approval, press Release on each platform, then check the
      App Store page installs on each device.
- [ ] After release, the website's "Coming soon to the App Store" line needs
      an App Store link and a redeploy. That step isn't in the plan yet.
