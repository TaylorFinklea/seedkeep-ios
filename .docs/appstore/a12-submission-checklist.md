# A12: App Store submission checklist (Seedkeep 1.0.0, build 56)

Written 2026-12-04 from a read-only audit of both repos and the live site.
App Store Connect is the authority on where each field lives; if a field sits
on a different page, follow the page. Plan: `.docs/ai/plans/2026-11-20-release-55.md`,
task A12. Owner checklist: umbrella `.docs/ai/phases/2026-11-20-v1-plan.md`, section 6.

The build to submit is **1.0.0 (56)**, cut from `9574378` on 2026-12-03. The
commits after it change docs and one DEBUG-only screenshot fixture, so no new
build is needed.

Dates: Mac decision **Dec 10**, code freeze **Dec 14**, submit **Dec 17**
(earlier if part 1 is done), press Release **by Dec 30**.

## Part 1: Before you submit (blocks submission)

1. **Build-56 device checks** (section 6). Nothing is recorded yet. The
   build-55 checks were never recorded either, so do them all once, on build 56:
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
2. **Mac decision by Dec 10.** The fallback fires unless a Mac build 56 is
   uploaded, processed and installable from TestFlight by Dec 10 (a Mac build
   55 does not count). macOS is not in the App Store Connect record yet, so
   adding it is only the first step. Either:
   - [ ] add macOS (My Apps → Seedkeep → "+" → macOS; check it reads 1.0.0),
         then a Mac build 56 upload, Mac checks, Mac icon approval and six Mac
         screenshots follow, each with its own go-ahead; or
   - [ ] take the fallback: iPhone and iPad only, Mac in 1.0.1. Then the
         description drops the Mac (`.docs/launch.md` says which lines), and
         the website needs an edit and a redeploy, because it names the Mac on
         the home, support and privacy pages.
3. - [ ] **Climate data terms.** `Seedkeep/Resources/Climate/SOURCES.md`
         still has an open check: the redistribution and attribution terms for
         the USDA hardiness-zone data read through the phzmapi.org mirror (the
         Census ZIP data is public domain). Your content-rights answer depends
         on it.
4. - [ ] **Privacy-policy delete steps.** Check the iCloud delete path on a
         real iPhone (Settings → [your name] → iCloud → storage → Seedkeep) and
         on the Mac if it ships. Report what the labels say now; the live
         policy already publishes these steps.
5. - [ ] **Old in-app purchases.** In App Store Connect → Monetization,
         report whether any IAP or subscription from the server era still
         exists. Leave it alone; 1.0 ships with none.
6. - [ ] **Agreements.** Business → Agreements: the Free Apps agreement is
         active and nothing waits for acceptance.

## Part 2: Once for the app (shared by iPhone, iPad and Mac)

- [ ] **App Privacy:** "Data Not Collected" (your decision of 2026-10-22,
      rechecked 2026-11-19), or the conservative reading that declares Photos
      and Coarse Location. The reasoning is in
      `.docs/ai/app-store-submission-notes.md`. Privacy policy URL:
      `https://seedkeep.app/privacy`.
- [ ] **Pricing:** Free. **Availability:** United States only.
- [ ] **Content rights:** the app shows third-party data (USDA zones, Census
      ZIP data, NOAA frost-date normals, Apple Weather). Answer once part 1, item 3 is settled.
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
- [ ] **Build:** select **56** by number, never "the latest". Confirm it is
      processed and shows no "Missing Compliance". Build 56 declares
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
