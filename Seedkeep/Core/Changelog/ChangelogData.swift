/// One user-facing change in a release, tagged by category.
struct ChangelogChange {
    let category: ChangelogCategory
    let text: String
}

/// The three change categories, each carrying its own display title and SF Symbol. The colour
/// is chosen by the view that shows them (`WhatsNewSheet`), so Core carries no design tokens.
enum ChangelogCategory: CaseIterable {
    case new, improved, fixed

    var title: String {
        switch self {
        case .new:      "New"
        case .improved: "Improved"
        case .fixed:    "Fixed"
        }
    }

    var symbolName: String {
        switch self {
        case .new:      "sparkles"
        case .improved: "wand.and.stars"
        case .fixed:    "ladybug"
        }
    }

}

/// One shipped release. `build` (CFBundleVersion) is the ordering + detection
/// key; `version` (marketing) leads the display.
struct ChangelogRelease: Identifiable {
    var id: Int { build }
    let version: String
    let build: Int
    let date: String?
    let headline: String?
    let changes: [ChangelogChange]
}

/// The changelog itself — the source of truth, authored newest-first.
/// `release.sh` refuses to cut a build whose number has no entry here.
enum ChangelogData {
    static let releases: [ChangelogRelease] = [
        ChangelogRelease(
            version: "1.0.0",
            build: 58,
            date: nil,
            headline: "Watering reminders fixed",
            changes: [
                ChangelogChange(category: .fixed,
                    text: "Watering reminders now go out after a dry stretch. They wait for three days of recent rainfall, and Seedkeep never received those days, so they never fired."),
                ChangelogChange(category: .improved,
                    text: "On iPad and Mac, the Seeds table responds faster when you select rows or edit a cell in a large collection."),
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 57,
            date: nil,
            headline: "Climate data credits and fixes",
            changes: [
                ChangelogChange(category: .improved,
                    text: "Settings → Data sources and Home location credit the hardiness-zone data to USDA and the PRISM Climate Group at Oregon State University."),
                ChangelogChange(category: .fixed,
                    text: "ZIP code locations now come from the U.S. Census Bureau, which corrects the weather location for some ZIP codes, such as several in Honolulu and San Bernardino County."),
                ChangelogChange(category: .fixed,
                    text: "About 300 ZIP codes missing from the 2023 zone map's ZIP list now take their zone from the map itself. To update a home ZIP you saved before, open Settings → Home location and tap Save if it is available."),
                ChangelogChange(category: .fixed,
                    text: "Planting windows that use the weather forecast, and Weather watch in Settings → Notifications, now show the Apple Weather mark and a link to its data sources."),
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 56,
            date: nil,
            headline: "Bring your seed spreadsheet",
            changes: [
                ChangelogChange(category: .improved,
                    text: "Import reads common spreadsheet column names such as Variety, Qty, Source and Location, so most sheets work without renaming columns."),
                ChangelogChange(category: .improved,
                    text: "Cells like “2 pkts” and dates like “3/15/2023” are read as a packet count and a year."),
                ChangelogChange(category: .improved,
                    text: "Status words such as Have, Want and Used up are understood."),
                ChangelogChange(category: .improved,
                    text: "The import preview lists any columns that were not imported."),
                ChangelogChange(category: .improved,
                    text: "When you have no seeds yet, the Seeds screen offers to import a spreadsheet."),
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 55,
            date: nil,
            headline: "Photos, recommendations, and journal fixes",
            changes: [
                ChangelogChange(category: .improved,
                    text: "Seed and journal photos are back in iCloud gardens. If a photo needs attention, you can retry it directly."),
                ChangelogChange(category: .improved,
                    text: "Journal entries and checklist changes now sync sooner between your devices."),
                ChangelogChange(category: .fixed,
                    text: "Today in your garden now handles leap-day dates correctly."),
                ChangelogChange(category: .fixed,
                    text: "Journal entries now keep their selected date in the Daybook in every time zone."),
                ChangelogChange(category: .fixed,
                    text: "Garden and Bed Detail planting events now keep their stored date in every time zone."),
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 54,
            date: nil,
            headline: "Photos, faster sync, and journal fixes",
            changes: [
                ChangelogChange(category: .improved,
                    text: "Seed and journal photos are back in iCloud gardens, including shared gardens. If a photo needs attention, you can retry it directly."),
                ChangelogChange(category: .improved,
                    text: "Journal entries and checklist changes now sync sooner between your devices."),
                ChangelogChange(category: .fixed,
                    text: "Today in your garden now handles leap-day dates correctly."),
                ChangelogChange(category: .fixed,
                    text: "Journal entries now keep their selected date in the Daybook in every time zone."),
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 53,
            date: nil,
            headline: "Photos and faster garden sync",
            changes: [
                ChangelogChange(category: .improved,
                    text: "Seed and journal photos are back in iCloud gardens, including shared gardens. If a photo needs attention, you can retry it directly."),
                ChangelogChange(category: .improved,
                    text: "Journal entries and checklist changes now sync sooner between your devices."),
                ChangelogChange(category: .fixed,
                    text: "Today in your garden now handles leap-day dates correctly."),
            ]
        ),
        ChangelogRelease(
            version: "0.4.0",
            build: 52,
            date: nil,
            headline: "Account deletion improvements",
            changes: [
                ChangelogChange(category: .new,
                    text: "Account deletion now works correctly for everyone, including shared gardens. When you delete your account as a shared garden owner, you can transfer ownership to someone else first."),
            ]
        ),
        ChangelogRelease(
            version: "0.4.0",
            build: 51,
            date: "Jul 21, 2026",
            headline: "See what's new",
            changes: [
                ChangelogChange(category: .new,
                    text: "A 'What's New' summary now appears when you open a fresh build, with New, Improved, and Fixed highlights. Browse past releases anytime from Settings → What's New."),
            ]
        ),
        ChangelogRelease(
            version: "0.4.0",
            build: 50,
            date: "Jul 17, 2026",
            headline: "Sharing & recovery polish",
            changes: [
                ChangelogChange(category: .new,
                    text: "Recover garden entries that didn't make it into a shared garden — Settings flags any that need your review."),
                ChangelogChange(category: .improved,
                    text: "Sharing is simpler — gardens are now shared entirely through iCloud."),
                ChangelogChange(category: .fixed,
                    text: "Old invite links now explain that sharing moved to iCloud instead of failing."),
            ]
        ),
    ]
}
