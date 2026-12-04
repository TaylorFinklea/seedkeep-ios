# Build 57: Apple Weather attribution

> Owner decision, 2026-12-04: "Fix it in 57" (A12 checklist part 1, item 7). Build 57 is
> committed (`07b42f6`) but not uploaded, so this lands in the same build number.

**Goal:** wherever Seedkeep shows WeatherKit-derived data, show the Apple Weather trademark
and the legal link to Apple's other data sources, as Apple's WeatherKit terms require.

## Evidence (2026-12-04)

Apple's rule, from <https://developer.apple.com/weatherkit/get-started/>: an app that
displays Apple weather data (other than alerts or value-added products) must "clearly
display the Apple Weather trademark ( Weather), as well as the legal link to other data
sources". App Review guideline 5.2.5 defers to that. `WeatherService.shared.attribution`
(async, throws, needs the network) returns a `WeatherAttribution` with
`combinedMarkLightURL`, `combinedMarkDarkURL`, `squareMarkURL`, `legalPageURL` and
`legalAttributionText`. Apple's pages give no placement rule. The legacy
`https://weatherkit.apple.com/legal-attribution.html` now 308-redirects to
`https://developer.apple.com/weatherkit/data-source-attribution/`.

Where WeatherKit data reaches the user (full code sweep plus a completeness check):

| Site | What | Attribution today |
|---|---|---|
| `RecommendationPanel` (Seed detail "Planting window", Add planting event "planting window") | `refined` verdict chip, gradient-bar scores, weather note | none |
| Settings → Notifications → weather watch (shown while a weather warning is on) | refresh status from the forecast | footer link with the plain word "Weather", no Apple mark, legacy URL |
| Local frost, heat and water notifications | weekday and forecast temperature | cannot carry a link |

No widgets, extensions or other screens use WeatherKit. macOS shares the same views.

`RecommendationStore.refinedRecommendation` returns a non-nil `RefinedRecommendation`
even when the forecast is empty (fetch failed, or sample-garden mode), with the baseline
unchanged. So `refined != nil` does not mean a forecast was used.

## Tasks

### 1. Know when a forecast was used

- `RefinedRecommendation` (`WeatherKitRefiner.swift`) gains `let usedForecast: Bool`, true
  exactly when `refine` received a non-empty forecast.
- Tests in `WeatherKitRefinerTests.swift`: empty forecast → false; a non-empty forecast with
  no adverse rule → true; with the frost rule firing → true. Update other constructors of
  `RefinedRecommendation` (previews, tests).

### 2. One attribution store and view

New `Seedkeep/Core/Weather/WeatherAttributionStore.swift` (`@MainActor @Observable`):
- **Assets:** the light and dark combined-mark PNG bytes and `legalPageURL`, from
  `WeatherService.shared.attribution` plus a download of both mark URLs. Each PNG must
  decode as an image (ImageIO) or the load fails.
- **One load at a time:** `refreshIfNeeded()` starts a store-owned task (not a view task, so
  dismissing a view can't cancel it) unless one is running, one succeeded this launch, or
  one failed in the last 60 seconds. A failure keeps the last good assets.
- **Disk cache:** a successful load is saved as JSON in the Caches directory and read back
  at launch, so the official mark shows offline once it has loaded at least once.
- **No network, no cache** in sample-garden mode (`DevicePreferences.isSampleGarden`, which
  is Release-safe) and in unit tests, unless the DEBUG `-SeedkeepFixtureForecast` argument
  is set (task 5). The loader and cache location are injected for tests.

New `Seedkeep/Features/Weather/WeatherAttributionView.swift`, three stacked lines (no
`ViewThatFits`):
1. **Mark:** the cached combined mark for the colour scheme, `.resizable().scaledToFit()`,
   height `@ScaledMetric(relativeTo: .footnote)` base 12 pt, one accessibility element
   labelled "Apple Weather". Before the mark has ever loaded: the text "Apple Weather". No
   `apple.logo` stand-in.
2. **Notice** (Apple's value-added rule asks for one): "Seedkeep modifies the forecast data
   to give this guidance." Footnote, muted.
3. **Legal link:** "Other data sources" to `legalPageURL`, or before that has loaded to
   `https://developer.apple.com/weatherkit/data-source-attribution/`. Footnote, accent,
   underlined, `WBMetrics.minTouchTarget` height (0 on the Mac), `.buttonStyle(.borderless)`
   so a tap elsewhere in a Form row doesn't open it, accessibility label "Apple Weather data
   sources". It opens in the browser, which shows the page; `legalAttributionText` is not
   needed.
- `.task { store.refreshIfNeeded() }`.

### 3. Use it

- `RecommendationPanel`: below `reasoningRow`, `WeatherAttributionView()` when
  `refined?.usedForecast == true`. This covers Seed detail and Add planting event on every
  platform, including a stale same-location forecast kept after a fetch error.
- `NotificationsSettingsView` weather-watch footer: replace the plain "Weather" button
  with `WeatherAttributionView()`; it is a standing credit while any weather warning is on.
- `WarningCopy`: replace `weatherKitAttribution` and `weatherKitAttributionURL` with the
  view's strings and `weatherDataSourcesURL`; update `WarningCopyTests`.
- **Notifications keep their text** (owner decision 2026-12-04, "Credit in app only"):
  they fire only while a weather warning is on, which is when the weather watch footer
  shows the full credit.

### 4. Changelog and docs

- Build 57 changelog, a new `.fixed` entry: "Planting windows that use the weather forecast,
  and Weather watch in Settings → Notifications, now show the Apple Weather mark and a link
  to its data sources."
- A12 checklist part 1 item 7: resolved in build 57. Device checks gain: with a home ZIP and
  network, a tender seed's Seed detail shows the Apple Weather mark and "Other data sources"
  opens Apple's page; the weather watch footer shows the same.
- Content rights answer already names Apple Weather.
- Both `current-state.md` files.

### 5. Verification

- Unit tests: `usedForecast` in `WeatherKitRefinerTests`; in `RecommendationStoreTests`,
  fresh, empty and stale-after-error forecasts; `WeatherAttributionStoreTests` with an
  injected loader for coalescing (two calls, one load), the disk cache round trip, failure
  then recovery after 60 s, and no network or cache in sample-garden mode.
- A DEBUG-only launch argument, `-SeedkeepFixtureForecast`, gives the sample garden a mild
  10-day forecast and lets the attribution store load. Without it the sample garden is
  unchanged, so the audit and the approved screenshots are not affected. With it, capture
  Seed detail (a tender seed) and Notifications (frost warning switched on by hand) in light,
  dark and accessibility XXXL on the iPhone simulator, and build the Mac target. If
  WeatherKit refuses the simulator build, the captures show the "Apple Weather" text
  fallback and the real mark is checked on the TestFlight build (A12 device check).
- The audit runs unchanged: the sample garden has no forecast and no warning switched on,
  so neither placement is on screen there. This is stated in the report.
- Focused suites, the full gate, then diff reviews before commit (`gpt-6.2-astra`,
  `gemini-4-hydrogen-high`, fresh Sonnet).
- Reviewer notes gain the steps to reach both placements.

## Not in scope

- Changing notification text, the sample garden's forecast, or the Add planting footer copy.
- Weather alerts (Seedkeep shows none).

## Plan review dispositions (2026-12-04)

Codex `gpt-6.2-sol`:
1. Notifications show forecast values without credit. **Owner decision:** credit in app only.
2. No modification notice for value-added output. **Adopted:** the notice line.
3. The `apple.logo` stand-in is unofficial and the mark fails offline. **Adopted:** disk-cached
   official marks and a plain-text fallback. Rejected: hiding forecast guidance when the mark
   can't render, which is out of proportion once the mark is cached.
4. `legalAttributionText`. **Rejected:** the link opens the page itself in the browser; the
   text is Apple's fallback for apps that can't.
5. Coalescing and recovery. **Adopted:** a store-owned task, 60 s retry, tests.
6. Use `DevicePreferences.isSampleGarden`; keep cached-forecast provenance. **Adopted.**
7. Layout acceptance. **Adopted:** aspect ratio, wrapping lines, VoiceOver, XXXL and Mac checks.
8. The audit can't reach either placement. **Adopted in part:** DEBUG captures with
   `-SeedkeepFixtureForecast` and reviewer-note steps. Rejected: changing the sample garden or
   the audit before the freeze.
9. Review gates and umbrella scope. **Adopted.**

Gemini `gemini-4-neon-high` (second attempt; the first timed out with a refused command):
1. A `Link` in a Form row takes the row's taps. **Adopted:** `.buttonStyle(.borderless)`.
2. `FixtureMode` is compiled out of Release. **Adopted** (same as Codex 6).
3. `.pagesToEnd` can't reach the footer. **Adopted:** dropped; see task 5.
4. `AsyncImage` and a memory-only cache. **Adopted:** decoded bytes from the disk cache, no
   `AsyncImage`, no `ViewThatFits`.
5. `apple.logo` is restricted. **Adopted** (same as Codex 3).
6. Dynamic Type and VoiceOver. **Adopted:** `relativeTo: .footnote`, underline, link label.
7. macOS. **Adopted:** borderless style, existing zero touch target on the Mac, Mac build.
8. Test gaps. **Adopted.**

## Verification notes (2026-12-04)

- Focused suites: 45 tests in 5 suites pass. The macOS target builds with no warnings.
- Simulator, `-SeedkeepFixture -SeedkeepFixtureForecast` on "Seedkeep iPhone": WeatherKit
  served the real combined mark, black in light appearance and white in dark. Seed
  detail (Santo, French Single Mix) and the Weather watch footer (frost warning switched on
  by hand, then off again) show mark, notice and link. The link opened Apple's
  "WeatherKit - Data Sources" page.
- Found at the largest text size: the link truncated to "Other data sour…". Fixed with
  `.multilineTextAlignment(.leading)` on the text and `.fixedSize(horizontal: false,
  vertical: true)` on the link. A first attempt with the fixed size on the text inside the
  link made it wrap over the notice; on the link itself it wraps cleanly.

## Diff review dispositions (2026-12-04)

Reviews: Codex `gpt-6.2-astra`, Gemini `gemini-4-hydrogen-high`, fresh Sonnet. Each
disputed finding was then checked against the source by a separate skeptical verifier.

Adopted:
- **Reviewer notes sent App Review to a credit it could not reach** (Codex; verifier
  rated it high). Imported and hand-typed seeds have no growing info, so they show no
  planting window and no credit; only packet-scanned seeds do. Home location also needs
  Save. The notes and the A12 device check now go through Settings → Notifications, with
  Seed detail named for scanned seeds.
- **Retry while on screen** (Codex): the view keeps calling `refreshIfNeeded()` every
  `retryInterval` until the mark loads or the view goes away.
- **Voice Control label** (Codex, Sonnet): the link's label is now "Other data sources,
  Apple Weather", which starts with the visible words; a test checks the prefix.
- **Stale-after-error test** (all three): `RecommendationStore` takes an injected clock
  (default `Date.init`); a new test expires the cache, fails the refetch, and checks the
  old forecast is still used and credited.
- **A failed load keeps the cached mark** (all three): new test, which also checks the
  cache file is untouched.
- **`var` never mutated in Release** (Sonnet): now a `let` per build configuration.
- **Docs** (all three): item 7 no longer says "checked on device"; the "Apple's Apple
  Weather" typo is gone; current-state names the `-SeedkeepFixtureForecast` exception.

Rejected:
- **Notifications carry no credit** (Codex high, Gemini high): the owner decided on
  2026-12-04 to credit in the app only. Restated to the owner with this report.
- **A hung attribution load blocks retries** (Sonnet): `URLSession` fails offline at once
  and times out idle requests after 60 s, and nothing shows that `WeatherService.attribution`
  can wait forever; a speculative timeout race adds code without evidence.
- **ImageIO accepts a PNG with a corrupted payload** (Codex): true (verified with a
  script), but the marks arrive over HTTPS with a 200 status, and the check already
  rejects error pages. A PNG-only CRC walk would refuse the mark outright if Apple served
  another format.
- **Caches can be evicted, leaving the text fallback offline** (Gemini): the accepted
  design; the text, notice and link still credit Apple, and the next online launch reloads.
- **Mark width at the largest text size in the 300 pt inspector** (Gemini): about 186 pt
  at most, which fits; macOS doesn't scale it.
- **Add planting footer says "computed on this device"** (Gemini): the credit renders in
  that panel; the footer copy is out of scope for this plan.
- **44 pt link height** (Sonnet): the project's touch-target pattern (`WBMetrics`), 0 on Mac.
- **Audit can't reach either placement** (Gemini): known; covered by the simulator checks.
- **`project.yml` still says 56** (Gemini): `release.sh` bumps it after export.
- **Cache never expires; no https check on the cached URL; combine VoiceOver stops;
  weak shared-store test** (Sonnet): the next successful load replaces the cache, the URL
  comes from Apple, and the rest are optional.

Round 2 (after material fixes; same three reviewers):
- Sonnet: no high or medium findings. Its lows (a 60 s wake with the network off; no
  retry when a cached mark exists) match the design. **Rejected.**
- Codex medium, **adopted**: a scan can save a name only, so the A12 Seed detail step and
  the reviewer notes now name growing info such as frost tolerance or days to maturity.
- Codex lows, **adopted**: the cache-retention test now checks its failing loader ran;
  current-state says the 60 s retry applies while no mark has loaded.
- Codex lows, **rejected**: the 60 s wake while the network is off is harmless; view
  tasks left waiting on a slow load are bounded by that one load's URLSession timeout.
- Gemini medium, **rejected**: the view's retry can land up to about 120 s after a failure
  (it sleeps a full interval when opened mid-cooldown, or after a wall-clock step back).
  Only the graphic waits; the text credit, notice and link show throughout.
- Gemini lows: the cache-retention loader count is **adopted** (same as Codex). The stale
  test's equal-scores check is weak on its own, but its `usedForecast` check fails under
  the "drop the stale forecast" mutant, which was run. **Rejected.**

## Accessibility audit on `a76df34` (2026-12-04)

The audit failed with 33 unallowlisted findings, all from the climate commit `07b42f6`,
none from the Apple Weather change:
- Settings › Data sources: the four new credit lines (Dynamic Type, light and dark
  default, pages 1–3), which replaced two lines whose entries that commit removed, and
  one clipping finding for "ZIP code locations: U.S. Census Bureau" (dark default, page.2).
  The element screenshot shows that line whole.
- Home location page.1, new since that commit pages the screen, at light and dark XXXL:
  the toolbar Save (accepted at `top`) and three Dynamic Type findings with no element.
  Both page.1 screenshots show the visible text at the largest size.

Fix: allowlist entries only (`SeedkeepUITests/AuditAllowlist.swift`), on the precedents
already in the file; no app code changed.

Diff review (Codex, Gemini, Sonnet):
- **Adopted**:
  - The Home location reason now cites the light and the dark XXXL screenshots (Gemini,
    high), and names only the fonts Seedkeep sets in that state (Codex medium, Gemini
    medium): the toolbar Save is system-drawn, and `.wbCaption` shows only for an unknown ZIP.
  - The comment says which lines were seen on which pages (Codex, low).
  - The clipping entry cites the `.font` line, :347 (Sonnet, Gemini, low).
- **Rejected**:
  - *Narrow the clipping entry to dark default at page.2* (Codex medium, Gemini low).
    Settings entries match any page because paging varies between runs, and the line's
    layout does not depend on appearance; the existing wrap entries use the same reasoning.
  - *An element-less entry capped at 3 could hide a new defect* (Codex, Gemini medium).
    The audit names no element, so only the count can be checked. This is the same as
    the Add Seed entry, and the recheck condition covers a change.
  - *Keep Save at `top` and add page.1 only* (Codex, Gemini low). It is the same system
    button at every scroll position.
  - *"Every font" is broader than the screenshot* (Sonnet, low). The reason presents that
    as checked in the code, separate from what the screenshots show.

Rerun on this allowlist: PASS, all four configurations, 0 unallowlisted findings.
The three unnamed Home location findings recurred at page.1 in both XXXL configurations,
and the credit lines on Settings pages 1–3. The clipping finding did not recur.
