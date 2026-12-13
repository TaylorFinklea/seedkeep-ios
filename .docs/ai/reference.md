# Reference

Durable notes kept from the retired `current-state.md` (2026-12-04 and earlier).

## Watering reminders never fired (fixed in code 2026-12-12, PR #1; not in a build)

- Cause: `WeatherKitProvider.fetch` bundled `.daily` and `.daily(startDate:endDate:)`
  in one `weather(for:including:_:)` call. WeatherKit then returns the 10-day forecast
  in both slots (probe: history alone gives Nov 26-Dec 3; bundled "history" gives
  Dec 4-13), so `WaterEvaluator` always skipped with `insufficientHistory`.
- Fix: forecast and history are separate requests, run concurrently. This costs two
  WeatherKit credits per refresh (at most 12 a day under the 6-refresh cap). Don't
  re-bundle them. `WaterReminderHistoryTests` covers the forecast-polluted case.
- Still open: a 401 shows users "Couldn't reach the forecast", and the provider's
  `errorMessage` is never logged.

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
