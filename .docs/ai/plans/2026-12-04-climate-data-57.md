# Build 57: climate data credit and a clean ZIP table

> Owner decisions, 2026-12-04:
> - "Full fix in 57"
> - download the PRISM ZIP files, the Census Gazetteer and the PRISM zone shapefiles
> - accept the Alaska limitation below
>
> Research is in `.docs/appstore/climate-data-terms.md`. This is the A12 content-rights fix,
> not a feature. Revised after two rounds of plan review; the dispositions are at the end.

**Goal:** before the Dec 14 freeze, ship build 57 with two changes:
- the app credits the zone data, and shows Oregon State University's "not the official
  USDA map" disclaimer where zones appear;
- `zip_climate.csv` is rebuilt only from PRISM's 2023 data and the Census 2024 ZCTA
  Gazetteer, which removes phzmapi.org and its coordinates of unknown origin.

## Evidence (dry runs, 2026-12-04)

- **Zones:** PRISM's four ZIP files give a zone for 33,475 of the Gazetteer's 33,791
  ZCTAs. On the 33,452 ZIPs that build 56 and PRISM share, the zones are identical.
- **Missing from PRISM:** 316 ZCTAs: 298 in the lower 48, 96858 in Hawaii, and 17 in the
  territories (see the final run below). 300 of them
  are under 1 sq mi and 301 under 5 sq mi (campus, hospital and downtown single-building
  ZIPs). 299 of the 316 are in build 56, whose
  zones for them came from phzmapi. We do not know where phzmapi got those values.
- **Zone lookup for the missing ZIPs:** the build script's own lookup (PRISM's official
  2023 zone shapefile at the Census point) was checked against PRISM's published ZIP zones
  (scratchpad `tools/holdout.py`):
  - lower 48, `random.Random(57).sample(…, 400)` of the listed ZIPs: 373 of 400 exact, 26
    off by one half-zone, one off by three, none in no zone or two zones;
  - Hawaii, all 96 listed ZIPs: 63 exact, misses up to four half-zones (steep terrain).
    Only one Hawaii ZIP, 96858, takes its zone this way; it gets 12b, as in build 56.
  An earlier 388-of-400 figure for small ZIPs had no recorded recipe and is dropped. A
  nearest-neighbour rule matched 88% and is dropped.
- **Final run:** 33,475 ZIPs zoned directly and 299 from the shapefile (298 in the lower 48,
  96858 in Hawaii), 33,774 rows. 17 territorial ZCTAs are left out (00802, 00820, 00830,
  00840, 00850, 00851, 96799, 96910, 96913, 96915, 96916, 96917, 96928, 96929, 96950,
  96951, 96952): no PRISM layer covers them. Against build 56: 23 added, 0 removed, 165
  zone changes, all among the shapefile ZIPs (164 up one half-zone, one down).
- **Coordinates:** moving to Census points shifts a ZIP a median 1.6 km (90th percentile
  6.2 km). Of the 62 small ZIPs whose point jumps far, most were phzmapi errors:
  - eight Honolulu ZIPs (96820, 96848, 96850, …) sat in the ocean about 1,100 km away;
  - ten Southern California ZIPs (91708, 92350, 92415, …) shared one Mojave Desert
    point;
  - two Flagstaff ZIPs shared another point.
- **Known limitation, accepted by the owner:** a few Alaska ZCTAs come in pieces, and
  their Census point lies in a remote piece. Anchorage's 99503 is about 450 km west, and
  99695 is about 800 km away. Their zones come from PRISM's published ZIP list
  (99503 is 3a, unchanged from build 56); the weather location and Today's daylight
  times use the remote point. We record this and do not edit the official
  data.

## Sources (downloaded 2026-12-04 with the owner's approval; SHA-256)

From `https://prism.oregonstate.edu/phzm/data/2023/`:

| File | SHA-256 |
|---|---|
| `phzm_us_zipcode_2023.csv` | `bd5a10ad97d6442784421a488e0ddfb775c44ee64b0b4166f6508495c3a1283c` |
| `phzm_ak_zipcode_2023.csv` | `726bf7821c7ff73e390f148e0f68a431f2d9b3b95dcaff417c567c8090f39c70` |
| `phzm_hi_zipcode_2023.csv` | `c8f5d24bb83e126691673f2a15da24aaf575b02549fa3e0ab40fb5111bcc971b` |
| `phzm_pr_zipcode_2023.csv` | `ab71e6c925acbe30e4baea43de59dfc7cb42f3665c1458a4c61f0ecd646418b4` |
| `phzm_us_zones_shp_2023.zip` | `626f7cb3d59b0560ed5a3fbdcac39cf7a0e1bf1bfa67465fb52f1a0c2f7d9e7f` |
| `phzm_hi_zones_shp_2023.zip` | `eee35c5f22aec1467bdc479fc14432612a8798a194c6a8d1a5d0d7470f881bcf` |

From `https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2024_Gazetteer/`:

| File | SHA-256 |
|---|---|
| `2024_Gaz_zcta_national.zip` | `7b85c04a131672f58b38a950eb82855d5fd4054f0bd9bc3f69aa28897a714e3d` |

The inputs stay outside the checkout, in the session scratchpad. They are not committed.
The script pins their hashes, and `SOURCES.md` records the URLs and the access date.

## Tasks

### 1. Rewrite `scripts/build-climate-resources.py`

- **Usage:** `python3 -I scripts/build-climate-resources.py <source-dir>`, with no default
  path. Before parsing, the script verifies every input's SHA-256 and fails on any
  mismatch. It reads the zips in memory with `zipfile`.
- **Parsing:** strip header names and fields (the Gazetteer's last header has trailing
  spaces). A PRISM ZIP must be 1–5 ASCII digits before it is zero-padded to 5. Every ID
  must be 5 ASCII digits and unique within its file. Fail if two PRISM files give one ZIP
  different zones.
- **Shapefile reading:** exactly one `.shp`, `.dbf` and `.prj` per zip; the `.prj` is NAD83
  geographic degrees; the `.shp` header has file code 9994 and the file's length; the
  `.dbf` is as long as its header says and no record is marked deleted; every ring has at
  least four points; null shapes are skipped.
- **ZIP list:** the Gazetteer GEOIDs. ZIPs found only in PRISM's files (PO-box ZIPs with no
  ZCTA) stay out, as today.
- **Coordinates:** `INTPTLAT` and `INTPTLONG`, written exactly as Census gives them. They
  must parse as finite numbers with latitude in [-90, 90] and longitude in [-180, 180].
- **Zone:** PRISM's ZIP-file zone, lowercased. For a ZCTA that no ZIP file lists:
  - look up the zone at its Census point in every zone shapefile whose extent holds the
    point (the lower-48 and Hawaii extents do not overlap);
  - use an even-odd test over every ring of a feature, with per-ring bounding boxes, each
    edge taken lower end first;
  - collect hits as a set of zones, counting a point exactly on an edge as a hit for that
    zone; fail if the set has two zones, and leave the ZCTA out if it is empty.
- **Zone check:** every zone must be one of the 26 keys parsed from
  `Seedkeep/Core/Climate/ZoneFrostDates.swift`, and the script asserts that it parsed
  exactly 26.
- **Count check:** direct + sampled + left out must equal the Gazetteer count, and rows
  written must equal direct + sampled. Because the inputs are pinned, the script also pins
  the exact counts (33,791 ZCTAs, 33,475 direct, 299 sampled) and the 17 left-out ZIPs, so a
  reader bug that drops ZIPs fails the build.
- **Output:** `zip,lat,lon,zone`, sorted by ZIP, with `\n` line endings, written to a
  temporary file and moved into place only after every check passes. It is idempotent.
- **Report on stdout:**
  - the counts above, plus every left-out ZIP;
  - when a previous table exists: ZIPs added and removed, every zone change (old → new),
    and coordinate shifts (median, 90th and 99th percentile, max, count over 25 km),
    using haversine distance.

### 2. App text

- **Settings → Data sources** (`SettingsView.swift`, around lines 332–343). Five lines in
  the existing styles:
  1. Body: `2023 USDA Plant Hardiness Zone Map data`
  2. Body, its own line: `Not the official USDA Plant Hardiness Zone Map.`
  3. Caption, keeping PRISM's name, URL and access date together: `USDA Agricultural Research Service and PRISM Climate Group, Oregon State University: prism.oregonstate.edu/phzm, accessed December 4, 2026.`
  4. Body: `ZIP code locations: U.S. Census Bureau`
  5. Caption: `Frost dates estimated from the hardiness zone`
- **Home location** (`HomeLocationSettingsView.swift`, the location section footer, right
  under the zone): two lines.
  1. Footnote in ink, its own line: `Not the official USDA Plant Hardiness Zone Map.`
  2. Footnote, muted, with the full citation: `Zone from 2023 USDA Plant Hardiness Zone Map data (USDA Agricultural Research Service and PRISM Climate Group, Oregon State University: prism.oregonstate.edu/phzm, accessed December 4, 2026). Frost dates are estimates for your zone, not measurements for your ZIP.`
- **No logos.**
- **`ClimateLookup.swift`:** update the doc comment on its sources, and set
  `reserveCapacity` to the new row count.

### 3. Tests (`SeedkeepTests/ClimateLookupTests.swift`)

- Update the header comment (the table is no longer built from the server).
- Repin 10001 to `40.750649, -73.997298`, zone 7b.
- Add 96848 → `21.301329, -157.814276`, zone 12b (Honolulu, no longer in the ocean).
- Add 92350 → `34.05294, -117.261599`, zone 10a, the Loma Linda ZIP that shared the desert
  point.
- Add the shapefile ZIPs 02199 → 7a and 96858 → 12b, and the left-out 00802 → nil.
- Keep 00601 (Puerto Rico), 99501 and the other cases; they must pass unchanged.
- Run the focused suite, then the gate.

### 4. Audit

- First run: take out the allowlist entries that name the old labels ("USDA ARS Plant
  Hardiness Zone Map (2023)", "U.S. Census Bureau", "Frost dates estimated from the
  hardiness zone"), so the new text is audited fresh.
- Triage what it finds under the a11y triage rules, adding entries only where screenshots
  or source give evidence.
- Check the Settings block and the Home location footer at default size and at
  accessibility XXXL. The Home location stop gains `.pagesToEnd` in `AuditManifest.swift`
  so the footer under the zone is audited, not only the top of the screen.
- Fix any line cited in an allowlist entry that the edits shift.
- The What's New screen shows the new changelog entry, so read its findings too.

### 5. Changelog (`ChangelogData.swift`)

New first entry: `1.0.0`, build 57, headline `Climate data credits and fixes`. Fill the
counts from the final report:

- `.improved`: "Settings → Data sources and Home location credit the hardiness-zone data to
  USDA and the PRISM Climate Group at Oregon State University."
- `.fixed`: "ZIP code locations now come from the U.S. Census Bureau, which corrects the
  weather location for some ZIP codes, such as several in Honolulu and San Bernardino
  County."
- `.fixed`: "About 300 ZIP codes missing from the 2023 zone map's ZIP list now take their
  zone from the map itself. To update a home ZIP you saved before, open Settings → Home
  location and tap Save if it is available."

Do not claim the old zones were from 2012.

### 6. Docs

- **`Seedkeep/Resources/Climate/SOURCES.md`** (it ships in the app bundle with the rest of
  `Resources`): the sources, URLs, access date and hashes, the shapefile rule, the OSU
  terms, and the Alaska limitation. Remove the open release check.
- **`.docs/appstore/climate-data-terms.md`:** resolved in build 57.
- **A12 checklist:**
  - the iPhone and iPad candidate becomes 57, and its device checks run on 57;
  - the Mac rule keeps its Dec 10 deadline but now needs a Mac build 57 or later: Mac
    builds 55 and 56 carry the old table without the credit, and the Content Rights answer
    covers every platform (the umbrella roadmap changes with it);
  - content rights: Yes, with the sources in `SOURCES.md`;
  - testers re-save their home ZIP if Save is available;
  - an upgrade check: a device that saved 96848 under build 56 is offered Save, and after
    Save the weather loads for Honolulu;
  - a check that both screens show the disclaimer.
- **Submission notes:** build 57.
- **Both `current-state.md` files.**

### 7. Reviews and release

1. Diff reviews before the code commit: `gpt-6.2-astra`, `gemini-4-hydrogen-high` and a
   fresh Sonnet.
2. Commit everything, this plan included, so the tree is clean for `release.sh` (the
   inputs live outside the checkout).
3. Full gate and audit on the final commit.
4. Upload go-ahead, then `SIM_UDID=DD9BE2B2-F191-459F-8B5B-1AD8B252B171 ./scripts/release.sh`.
   It bumps `project.yml` from 56 to 57 and commits the bump. Before export, its archive
   check (`verify-release-archive.sh`) now compares the archived `zip_climate.csv` and
   `SOURCES.md` with the committed files and stops the upload if either differs.
5. Push go-ahead.

## Not in scope

- A launch-time refresh of cached home climate.
- PO-box ZIPs.
- Per-ZIP frost dates.
- The website, which lists no data sources.
- Mac work beyond the rule above.
- Fixing the Alaska multi-part ZCTAs.

## Plan review dispositions (2026-12-04)

Codex `gpt-6.2-sol`:

1. Alaska coordinate moves. **Partly adopted:**
   - adopted: reviewed all 62 large moves, where Census is right for most;
   - rejected: overrides for the Alaska ZIPs, because the owner accepted the limitation
     and their zones come from PRISM's published ZIP list either way.
2. The 30 km fill is unsound. **Adopted:** replaced with the official shapefile lookup.
3. The disclaimer is buried. **Adopted:** its own line, the Home location footer, the
   exact access date.
4. Release clean tree and archive check. **Adopted.**
5. Counts and the 2012 inference. **Adopted.**
6. Cached ZIPs. **Partly adopted:**
   - adopted: testers are told to re-save, and the changelog says so;
   - rejected: deriving backfill frost dates from the cached zone, because only sampled
     single-building ZIPs can change zone and only pre-frost-date caches backfill. That
     is too rare for new code before the freeze.
7. Parser and validation. **Adopted.**
8. Audit suppressions on new labels. **Adopted.**
9. The A12 Mac rule. **Adopted.**

Gemini `gemini-4-neon-high`:

1. The fill. **Adopted** (same as Codex 2).
2. The disclaimer. **Adopted** (same as Codex 3).
3. Changelog counts and the "military" label. **Adopted.**
4. `zfill` and validation. **Adopted.**
5. Shifted allowlist citation and What's New. **Adopted.**
6. `reserveCapacity` and the stale comment. **Adopted.**
7. Test changes. **Adopted.**
8. Release hygiene and the bundled `SOURCES.md`. **Adopted, except:** `SOURCES.md`
   stays bundled, as it already is.

## Second-round plan review dispositions (2026-12-04)

Run against the implemented change. Codex `gpt-6.2-sol`:

1. The archive hash check came after upload. **Adopted:** the archive check compares the
   climate files before export; the fixture test covers a stale table, a missing table
   and a missing `SOURCES.md`.
2. A Mac build 56 would carry the old table. **Adopted:** the Mac rule needs build 57 or
   later.
3. The disclaimer sits apart from the zone. **Partly adopted:**
   - adopted: Home location shows it on its own ink line right under the zone; the Home
     location audit pages to the end; PRISM's name, URL and date share one line;
   - rejected: qualifying the "02199 · Zone 7a" summary row in Settings, because the same
     screen's Data sources block carries the disclaimer, and the row only links to Home
     location, which carries it too.
4. Wrong coverage breakdown and tautological counts. **Adopted:** 298 + 1, exact counts and
   the left-out set pinned, acceptance tests, the unreproducible 388 figure dropped.
5. Boundary ties. **Adopted:** on-edge detection, hits as a set of zones, failure on a tie.
6. The upgrade check. **Adopted:** the 96848 device check. The deferred backfill stays
   deferred. A device that saved 02199 under build 56 keeps 6b and its frost dates until it
   re-saves; the changelog tells it to.

Gemini `gemini-4-neon-high`:

1. Counts are tautological. **Adopted** (same as Codex 4).
2. Home location is audited only at the top. **Adopted:** `.pagesToEnd`.
3. The archive hash check came after upload. **Adopted** (same as Codex 1).
4. Shapefile reader robustness. **Adopted:** member, magic, length, deletion-flag and ring
   checks. Its null-shape crash and missing `.prj` check were in the scratchpad prototype,
   not in the script, which already skipped null shapes and checked the `.prj`.
5. Edge ties, the list of hits and the Hawaii check. **Adopted:** edges taken lower end
   first, a set of hits, all 96 Hawaii ZIPs checked. The region choice by layer extent was
   already in the script; the pinned left-out set catches any new ZIP outside both layers.
6. The 118-character Settings line at accessibility XXXL. **Adopted:** split into a short
   body line and a caption; the audit checks the result.
7. `zfill` before validation. **Adopted:** 1–5 ASCII digits are checked first, with
   `re.fullmatch`.
8. Smaller items. **Adopted:** the caption no longer says "ZIP code zones", the 92350 zone
   is pinned, and the changelog says "tap Save if it is available". Already done: the
   Section D and E allowlist entries, the shifted citations and the `ClimateLookup` comment.
   `SOURCES.md` holds no local paths or review notes.

## Diff review dispositions (2026-12-04)

Codex `gpt-6.2-astra`:

1. The archive check compared against the working tree. **Adopted:** it compares against
   the files committed at HEAD, and the fixture test uses those blobs.
2. The Honolulu upgrade check had no visible pass condition. **Partly adopted:** it now
   uses Settings → Notifications → Weather watch with a warning switched on. Rejected:
   checking stored coordinates, which no screen shows.
3. Umbrella docs still named build 56. **Adopted:** the v1 plan's Mac trigger and device
   checks, the roadmap and both current-state files name 57.
4. Home location lacked the URL and access date. **Adopted:** its footer carries the full
   citation.
5. The Settings summary can show a zone saved under build 56. **Rejected:** keeping the
   saved value until the user re-saves is the approved behaviour, and the changelog says to
   re-save.
6. A wrong but valid sampled zone would pass. **Adopted:** the script pins a digest of the
   299 assignments, which Codex reproduced independently.
7. The plan's 316 breakdown. **Adopted.**
8. The Alaska note claimed how PRISM computed zones. **Adopted:** it now says only that the
   zone is PRISM's published one and the weather location is remote.
9. The regenerated CSV was mode 0600. **Adopted:** it is written 0644.

Gemini `gemini-4-hydrogen-high` (second attempt; the first was refused a file read and
does not count):

1. Paging Home location will hit "top"-only allowlist entries. **Accepted as audit work:**
   the audit run after commit triages it on evidence.
2. `SOURCES.md` overstated the Home location credit. **Adopted** (now true, with Codex 4).
3. The working-tree comparison, a stale `SOURCES.md` case, and gating the archive test.
   **Adopted** except gating the archive test in CI or the gate, which is outside this
   change.
4. Today shows no weather. **Adopted** (with Codex 2).
5. The roadmap's import check named build 56. **Adopted.**
6. Test gaps. **Partly adopted:** 02199 and 96858 coordinates are pinned. Rejected:
   synthetic geometry tests (the pinned counts, left-out set and digest catch drift) and a
   build-57 changelog test (`release.sh` refuses a build without an entry).

Sonnet (fresh subagent):

1. The frost-dates allowlist citation pointed at the `Text` line. **Adopted:** it cites the
   `.font` line, 350.
2. No allowlist entries for the new copy. **Accepted as audit work.**
3. The archive check doesn't verify the committed CSV against the script. **Rejected:**
   the committed CSV is what the diff reviews check, and the script's pins catch a
   regenerated table that drifts.
4. The shipped table isn't tested as a whole. **Adopted:** a test resolves all 100,000
   five-digit ZIPs and expects 33,774.
5. The Home location disclaimer is footnote size. **Kept:** it has its own ink line right
   under the zone, and Settings shows it at body size. The owner can ask for larger.

## Second diff-review round (2026-12-04)

Sonnet and Gemini `gemini-4-hydrogen-high`: nothing material. Sonnet's low items: the Home
location allowlist entries are audit work; the terms doc and a dated website note keep their
history.

Codex `gpt-6.2-astra`:

1. Task A12 and the umbrella schedule still selected build 56. **Adopted:** both name 57.
2. The Honolulu check passes with no plantings. **Adopted:** it needs notifications allowed,
   a warning on and an active planting. Rejected: checking the coordinates sent to
   WeatherKit, which no screen shows.
3. Apple Weather attribution is missing where Seed detail shows a WeatherKit note.
   **Adopted as a tracked owner decision** (A12 checklist part 1, item 7). It predates this
   change and is not fixed in this commit.
4. Zone 12b shows Jan 1 and Dec 31 as frost dates. **Rejected for this change:** that
   display predates build 57, and a "no frost" label is new UI before the freeze.
5. A qualifying Mac build after 57 couldn't be selected. **Adopted:** select 57 for iOS and
   the exact Mac build that passed its checks.
6. The fixtures stopped testing HEAD against the working tree after commit. **Adopted:** a
   scratch-repository case; a verifier reverted to the working-tree comparison fails it.
7. The Alaska note left out daylight times. **Adopted.**
