# Reference

Durable notes kept from the retired `current-state.md` (2026-12-04 and earlier).

## Watering reminders never fired (fixed 2026-12-12, PR #1; first shipped in build 58)

- Cause: `WeatherKitProvider.fetch` bundled `.daily` and `.daily(startDate:endDate:)`
  in one `weather(for:including:_:)` call. WeatherKit then returns the 10-day forecast
  in both slots (probe: history alone gives Nov 26-Dec 3; bundled "history" gives
  Dec 4-13), so `WaterEvaluator` always skipped with `insufficientHistory`.
- Fix: forecast and history are separate requests, run concurrently. This costs two
  WeatherKit credits per refresh (at most 12 a day under the 6-refresh cap). Don't
  re-bundle them. `WaterReminderHistoryTests` covers the forecast-polluted case.
- No device check is recorded yet. The weather comes from the saved home ZIP, so a warm,
  dry ZIP can show it in winter; the submission checklist, part 1, has the steps.
- When a refresh succeeds but returns too little history, Settings doesn't say so. With no
  reminder pending it reads "No dry stretch in sight.", the same as a real no. "Water
  reminder needs 3+ days" is about a short forecast, not missing history.
- Still open: a 401 shows users "Couldn't reach the forecast", and the provider's
  `errorMessage` is never logged.

## Open weather reminder bugs (found in review 2026-12-21; after 1.0)

- A cancelled reminder blocks new ones until 7 days after it was due. This affects
  watering reminders and the heat-wave and first-of-season heat warnings. The service
  records the due date when it schedules, and keeps it when a later refresh removes the
  pending notification, so the evaluator treats it as sent. Rain or cooler weather
  entering the forecast does this even if it never comes. For watering, so does a time
  zone change, or losing the location, plantings or permission. Keeping the date when
  watering is switched off and on is deliberate (`clearKind`).
  - Reproduced by running `Evaluators.swift` on its own; the removals were read in
    `WeatherWarningsService`, not run.
  - For watering, the date is in two places, the `LocalWateringStateClient` ledger and
    `LocalForecastSnapshot.lastWaterFireDate`, and a fix has to clear or restore both.
    Neither can be cleared today: `put` keeps the later date and `persistSnapshot` ignores
    nil. Heat uses `lastHeatDomeFireDate`.
  - `futureLedgerWithoutPendingStillSkips` expects the skip because another device might
    have scheduled the reminder. The ledger has been device-only since N3.
- A failed history request discards a good forecast. `WeatherKitProvider.fetch` awaits
  both requests in one `do`, so either error means a cached forecast or `.failed`. Frost
  and heat warnings then miss the new forecast. `.failed` leaves pending warnings alone; a
  cached forecast plans them again from old data.
- A follow-up watering reminder loses its wording. A refresh while it is pending plans it
  again as `dryStretchStarting`, which replaces the "continuing" or "extended" text.
- The build 58 changelog entry says reminders "now go out after a dry stretch". It leaves
  out the warm-weather condition, and that nothing refreshes in the background, so someone
  has to open the app. Correct it in the next build's entry.

## WeatherKit setup

- The live forecast failed on a device in build 57 because WeatherKit was not enabled
  under App Services for `app.seedkeep.ios` in the developer portal. Apple's token
  endpoint (`weatherkit.apple.com/v3/token`) answered 401 until the owner enabled it;
  then the same probe got a 200 token and a forecast. No new build was needed.
  Not yet re-checked on a device.
- DEBUG launch arguments `-SeedkeepFixture -SeedkeepFixtureForecast` give the sample
  garden a mild 10-day forecast so the Apple Weather credit placements can be
  checked. The accessibility audit cannot reach either placement.

## Climate data

- `zip_climate.csv` is rebuilt from pinned PRISM 2023 and Census 2024 Gazetteer files
  by `scripts/build-climate-resources.py`: 33,774 ZIPs, 299 zoned from PRISM's zone
  shapefile, 17 territorial ZCTAs left out. phzmapi.org is gone.
- `verify-release-archive.sh` stops an upload whose climate files differ from HEAD.
- Known limitation, owner-accepted: Alaska multi-part ZCTAs (99503, 99695) have remote
  Census points.

## Screenshots

- `scripts/appstore-screenshots.sh` (setup, launch, capture, verify) uses two
  dedicated simulators, "Seedkeep Screenshots" (iPhone 17 Pro Max) and "Seedkeep
  Screenshots iPad" (iPad Pro 13-inch M5); it refuses any other simulator. Output goes
  to ignored `build/appstore-screenshots/`.
- Frame 02 (Brandywine with three photos) uses Unsplash License photos, downloaded
  with owner approval 2026-11-27: `JtbzOxGL12M`, `iB5mhiL1jZc`, `be_6TtI4Xfs`.
- Mac frames wait on Screen Recording permission and on macOS in App Store Connect.

## Known import limits (left for 1.1 title-row detection)

A multi-cell title row ("Seeds,2026"), a title above a one-column header, an
"Item #" column taking Name, and a US "State" column read as status. The import
preview's Columns section shows the mapping before saving.

## Local setup

- Simulators "Seedkeep iPhone" and "Seedkeep iPad" on iOS 27.
- `scripts/test-gate.sh --simulator-udid <iPhone>` runs both platforms.
- Mac release path: `verify-release-archive.sh ... macos` and `scripts/release-mac.sh`
  (no renumbering at upload).
