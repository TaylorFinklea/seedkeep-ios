# Launch — v1.0

Real content that gets pasted into App Store Connect plus the runbook for
signing, archiving, and uploading. Update when copy or labels change.

## App Store metadata

Store text for 1.0. The owner approved it on 2026-11-22. The copyright name is still to come.

- **Name:** Seedkeep
- **Subtitle (28/30):** `Seed inventory & garden plan`
- **Promotional text (162/170):** `Bring your seed spreadsheet and keep going: every packet in a sortable table, beds planned square by square, photos, and a garden journal, all in your own iCloud.`
- **Keywords (97/100):** `seed,seeds,garden,planner,inventory,packets,vegetable,journal,beds,spreadsheet,planting,frost,csv`
- **Copyright:** `© 2026 <name the owner supplies>`; the same string goes into `Seedkeep/Info-macOS.plist` as `NSHumanReadableCopyright`.
- **What's New:** a first version has no What's New field. TestFlight "What to Test": `The first App Store release of Seedkeep.`
- **Category:** Lifestyle (secondary: Reference). **Age rating:** 4+. **Price:** Free. **Availability:** United States.
- **URLs:** support `https://seedkeep.app/support`, marketing `https://seedkeep.app`, privacy `https://seedkeep.app/privacy`.

### Description

Checked against the code on 2026-11-22 (Track A, A8). Two sentences depend on build 56
(Track B, import tolerance): "reads common column names" and "tells you which columns it did
not import". Build 55's importer accepts only Seedkeep's own column names (any capitalization)
and ignores other columns silently. Recheck both against the shipped preview after B6. If the
Mac fallback is taken, change "iPhone, iPad and Mac" to "iPhone and iPad" and drop the Mac from
the two "On iPad and Mac" lines.

```text
Seedkeep is the seed spreadsheet you already keep, with the garden attached.

If your seed list lives in Excel or Google Sheets, save it as CSV and import it. Seedkeep reads common column names, shows you a preview before anything is saved, and tells you which columns it did not import. On iPad and Mac you can export your seeds back to CSV at any time.

YOUR SEEDS
• Every packet in one list: name, type, company, year, packets left, where it is stored, tags and notes.
• On iPad and Mac, a sortable, searchable table with quick edits and bulk changes.
• On iPhone and iPad, scan a packet's front and back to fill in a new seed, then review it before saving.
• Photos on every seed.

YOUR GARDEN
• Lay out beds as a grid and record what you planted in each square.
• Planting events with dates. For seeds you scan, planting windows for your home ZIP code (needs Apple Intelligence or your own AI key).
• Optional local reminders for planting, frost, heat and watering.

YOUR HISTORY
• A journal with entries, checklists and photos.
• See your journal entries from this time of year in past garden years.

YOURS
• No account and no Seedkeep server. Your garden is stored in your own iCloud and syncs between your iPhone, iPad and Mac.
• No ads, no analytics, no tracking.
• Once your garden has loaded, it keeps working without a connection and syncs when one returns.
```

Superseded 2026-11-20 by .docs/ai/plans/2026-11-20-release-55.md and .docs/ai/app-store-submission-notes.md.
