import Testing
import Foundation
@testable import Seedkeep
import SeedkeepKit

/// Seeds table, slice B: sorting, search, filters, counts, selection pruning, reveal and the export
/// selection rule. All pure over `SeedTableRow`.
@MainActor
@Suite("Seeds table — sorting, search, filters and selection")
struct SeedsTableModelTests {

    private static func row(
        _ id: String,
        name: String = "",
        variety: String = "",
        type: String = "",
        company: String = "",
        year: Int? = nil,
        packets: Int = 1,
        state: String = "active",
        location: String = "",
        tags: [String] = [],
        notes: String = "",
        verdictLabel: String = ""
    ) -> SeedTableRow {
        SeedTableRow(
            id: id,
            name: name,
            variety: variety,
            type: type,
            company: company,
            year: year,
            packets: packets,
            state: state,
            locationID: nil,
            locationName: location,
            tagIDs: [],
            tagNames: tags,
            notes: notes,
            verdict: nil,
            verdictLabel: verdictLabel,
            catalogID: nil,
            updatedAt: 1
        )
    }

    private static func ids(_ rows: [SeedTableRow]) -> [String] {
        rows.map(\.id)
    }

    // MARK: - Sorting

    @Test("name sorts both ways, and ties break by id")
    func nameSortAndTies() {
        let rows = [
            Self.row("c", name: "Basil"),
            Self.row("a", name: "Arugula"),
            Self.row("b", name: "Basil"),
        ]
        let ascending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.name, order: .forward)])
        let descending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.name, order: .reverse)])

        #expect(Self.ids(ascending) == ["a", "b", "c"], "equal names fall back to id ascending")
        #expect(Self.ids(descending) == ["b", "c", "a"], "reverse order still breaks ties by id")
    }

    @Test("blank text sorts last in both directions")
    func blanksLastForText() {
        let rows = [
            Self.row("blank", variety: ""),
            Self.row("zed", variety: "Zebra"),
            Self.row("ace", variety: "Ace"),
        ]
        let ascending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.variety, order: .forward)])
        let descending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.variety, order: .reverse)])

        #expect(Self.ids(ascending) == ["ace", "zed", "blank"])
        #expect(Self.ids(descending) == ["zed", "ace", "blank"], "blank stays last when reversed")
    }

    @Test("blank years sort last in both directions")
    func blanksLastForYear() {
        let rows = [
            Self.row("none"),
            Self.row("old", year: 2010),
            Self.row("new", year: 2024),
        ]
        let ascending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.yearSortKey, order: .forward)])
        let descending = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.yearSortKey, order: .reverse)])

        #expect(Self.ids(ascending) == ["old", "new", "none"])
        #expect(Self.ids(descending) == ["new", "old", "none"], "a missing year is never first")
    }

    @Test("numbers sort numerically, not as text")
    func numericPackets() {
        let rows = [
            Self.row("ten", packets: 10),
            Self.row("two", packets: 2),
            Self.row("zero", packets: 0),
        ]
        let sorted = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.packets, order: .forward)])
        #expect(Self.ids(sorted) == ["zero", "two", "ten"])
    }

    @Test("sorting by the stored state uses the raw value")
    func sortsByStatus() {
        let rows = [
            Self.row("w", state: "wishlist"),
            Self.row("a", state: "active"),
            Self.row("r", state: "archived"),
        ]
        let sorted = SeedsTableModel.sorted(rows, using: [KeyPathComparator(\SeedTableRow.state, order: .forward)])
        #expect(Self.ids(sorted) == ["a", "r", "w"])
    }

    @Test("a comparator on a column that is not sortable is ignored, and no comparator keeps id order")
    func unknownComparatorIgnored() {
        let rows = [Self.row("b"), Self.row("a")]
        let sorted = SeedsTableModel.sorted(rows, using: [])
        #expect(Self.ids(sorted) == ["a", "b"])
    }

    @Test("multiple sort keys preserve blanks, natural text order, and id ties")
    func multipleSortKeysAndTies() {
        let rows = [
            Self.row("blank", name: "  ", year: 2024),
            Self.row("ten", name: "Seed 10", year: 2024),
            Self.row("old", name: "Seed 2", year: 2020),
            Self.row("b", name: "Seed 2", year: 2024),
            Self.row("a", name: "Seed 2", year: 2024),
            Self.row("missing", name: "Seed 2"),
        ]
        let order = [
            KeyPathComparator(\SeedTableRow.notes), // unsupported columns are ignored
            KeyPathComparator(\SeedTableRow.name),
            KeyPathComparator(\SeedTableRow.yearSortKey, order: .reverse),
        ]
        let sorted = SeedsTableModel.sorted(rows, using: order)
        #expect(Self.ids(sorted) == ["a", "b", "old", "missing", "ten", "blank"])
    }

    // MARK: - Search

    @Test("search matches name, variety, company, type and notes, ignoring case")
    func searchFields() {
        let rows = [
            Self.row("name", name: "Cherokee Purple"),
            Self.row("variety", variety: "Brandywine"),
            Self.row("company", company: "Baker Creek"),
            Self.row("type", type: "Pepper"),
            Self.row("notes", notes: "Sow in March"),
            Self.row("tag", tags: ["Winter"]),
        ]
        func matches(_ query: String) -> [String] {
            Self.ids(SeedsTableModel.filtered(rows, SeedsFilter(search: query)))
        }

        #expect(matches("CHEROKEE") == ["name"])
        #expect(matches("brandy") == ["variety"])
        #expect(matches("baker") == ["company"])
        #expect(matches("pepper") == ["type"])
        #expect(matches("march") == ["notes"])
        #expect(matches("winter").isEmpty, "tags are not part of search")
        #expect(matches("   ").count == rows.count, "a blank query shows everything")
    }

    // MARK: - Filters and counts

    @Test("the lifecycle tab filters by stored state")
    func stateFilter() {
        let rows = [
            Self.row("a", state: "active"),
            Self.row("w", state: "wishlist"),
            Self.row("s", state: "saved"),
            Self.row("r", state: "archived"),
        ]
        var filter = SeedsFilter()
        filter.stateTab = .wishlist
        #expect(Self.ids(SeedsTableModel.filtered(rows, filter)) == ["w"])
        filter.stateTab = .all
        #expect(SeedsTableModel.filtered(rows, filter).count == 4)
    }

    @Test("the type filter matches the exact type")
    func typeFilter() {
        let rows = [
            Self.row("p1", type: "Pepper"),
            Self.row("t1", type: "Tomato"),
            Self.row("none"),
        ]
        var filter = SeedsFilter()
        filter.type = "Tomato"
        #expect(Self.ids(SeedsTableModel.filtered(rows, filter)) == ["t1"])
        #expect(SeedsTableModel.typeOptions(rows) == ["Pepper", "Tomato"], "blank types are not offered")
    }

    @Test("counts show every tab, honour search and type, and ignore the tab itself")
    func counts() {
        let rows = [
            Self.row("a1", name: "Basil", type: "Herb", state: "active"),
            Self.row("a2", name: "Thyme", type: "Herb", state: "active"),
            Self.row("w1", name: "Basil Thai", type: "Herb", state: "wishlist"),
            Self.row("s1", name: "Tomato", type: "Fruit", state: "saved"),
            Self.row("r1", name: "Basil old", type: "Herb", state: "archived"),
        ]
        var filter = SeedsFilter()
        filter.stateTab = .active
        let all = SeedsTableModel.counts(rows, filter: filter)

        #expect(all[.all] == 5, "with no search or type, every row counts toward All, whatever the tab")
        #expect(all[.active] == 2)
        #expect(all[.wishlist] == 1)
        #expect(all[.saved] == 1)
        #expect(all[.archived] == 1)

        filter.search = "basil"
        filter.type = "Herb"
        let searched = SeedsTableModel.counts(rows, filter: filter)
        #expect(searched[.all] == 3)
        #expect(searched[.active] == 1)
        #expect(searched[.wishlist] == 1)
        #expect(searched[.archived] == 1)
    }

    // MARK: - Selection and reveal

    @Test("selection pruning keeps only live ids and ignores hidden rows")
    func pruning() {
        let live: Set<String> = ["a", "b", "c"]
        #expect(SeedsTableModel.pruned(["a", "gone"], liveIDs: live) == ["a"])
        #expect(SeedsTableModel.pruned([], liveIDs: live).isEmpty)
    }

    @Test("revealing a hidden seed clears only the filters that hide it")
    func revealClearsHidingFilters() {
        let wishlist = Self.row("w", name: "Basil", type: "Herb", state: "wishlist")

        var filter = SeedsFilter()
        filter.stateTab = .active
        filter.type = "Fruit"
        filter.search = "zzz"
        let revealed = SeedsTableModel.revealing(wishlist, from: filter)

        #expect(revealed.stateTab == .all)
        #expect(revealed.type == nil)
        #expect(revealed.search == "")

        var keep = SeedsFilter()
        keep.type = "Herb"
        let unchanged = SeedsTableModel.revealing(wishlist, from: keep)
        #expect(unchanged.type == "Herb", "a filter that already shows the seed is kept")
        #expect(unchanged.stateTab == .all)
    }

    @Test("the export rows are the selection in table order, or else the filtered and sorted rows")
    func exportRowsRule() {
        let rows = [
            Self.row("c", name: "Carrot", state: "active"),
            Self.row("a", name: "Apple", state: "wishlist"),
            Self.row("b", name: "Bean", state: "active"),
        ]
        let sort = [KeyPathComparator(\SeedTableRow.name, order: .forward)]

        var filter = SeedsFilter()
        filter.stateTab = .active
        let filteredOnly = SeedsTableModel.exportRows(rows: rows, filter: filter, selection: [], sortOrder: sort)
        #expect(Self.ids(filteredOnly) == ["b", "c"], "no selection exports the filtered, sorted rows")

        let selected = SeedsTableModel.exportRows(rows: rows, filter: filter, selection: ["a", "c"], sortOrder: sort)
        #expect(Self.ids(selected) == ["a", "c"], "a selection exports those rows even when a filter hides them")
    }

    @Test("state labels come from the stored raw value")
    func stateLabels() {
        #expect(SeedsTableModel.stateLabel("wishlist") == "Wishlist")
        #expect(SeedsTableModel.stateLabel("archived") == "Archived")
        #expect(SeedsTableModel.stateLabel("mystery") == "Mystery")
    }


}

/// Reveal, the edit selection and the keyboard Delete gate.
@MainActor
@Suite("Seeds table — reveal, edit selection and the Delete gate")
struct SeedsTableReviewTests {
    private static func row(_ id: String) -> SeedTableRow {
        SeedTableRow(
            id: id, name: id, variety: "", type: "", company: "", year: nil, packets: 1,
            state: "active", locationID: nil, locationName: "", tagIDs: [], tagNames: [],
            notes: "", verdict: nil, verdictLabel: "", catalogID: nil, updatedAt: 1
        )
    }

    @Test("a reveal waits while no rows are loaded, and is dropped once rows are loaded without the seed")
    func revealOutcomes() {
        #expect(SeedsTableModel.revealOutcome(for: "a", in: []) == .pending)
        #expect(SeedsTableModel.revealOutcome(for: "a", in: [Self.row("b")]) == .missing)
        #expect(SeedsTableModel.revealOutcome(for: "a", in: [Self.row("a"), Self.row("b")]) == .found(Self.row("a")))
    }

    @Test("an edited or revealed seed joins the selection without dropping the others")
    func selectionAfterEdit() {
        #expect(SeedsTableModel.selectionAfterEdit(["x"], seedID: "a") == ["x", "a"])
        #expect(SeedsTableModel.selectionAfterEdit(["a"], seedID: "a") == ["a"])
    }

    // MARK: - Derived-rows memo

    @Test("the derived rows are reused until the rows, the filter or the sort change")
    func derivedCacheReuse() {
        let cache = SeedsTableDerivedCache()
        let rows = [
            Self.row("b", name: "Basil", type: "Herb"),
            Self.row("a", name: "Arugula", type: "Green", state: "wishlist"),
        ]
        let byName = [KeyPathComparator(\SeedTableRow.name, order: .forward)]

        let first = cache.derived(rows, filter: SeedsFilter(), sortOrder: byName)
        #expect(Self.ids(first.visible) == ["a", "b"])
        #expect(first.counts[.all] == 2)
        #expect(first.typeOptions == ["Green", "Herb"])

        _ = cache.derived(rows, filter: SeedsFilter(), sortOrder: byName)
        _ = cache.derived(Array(rows), filter: SeedsFilter(), sortOrder: byName)
        #expect(cache.computeCount == 1, "same rows, filter and sort reuse the last result")

        let reversed = cache.derived(rows, filter: SeedsFilter(), sortOrder: [KeyPathComparator(\SeedTableRow.name, order: .reverse)])
        #expect(Self.ids(reversed.visible) == ["b", "a"])

        let wishlist = cache.derived(rows, filter: SeedsFilter(stateTab: .wishlist), sortOrder: byName)
        #expect(Self.ids(wishlist.visible) == ["a"])
        #expect(wishlist.counts[.all] == 2, "counts ignore the tab itself")

        var edited = rows
        edited[0].name = "Zinnia"
        let afterEdit = cache.derived(edited, filter: SeedsFilter(), sortOrder: byName)
        #expect(afterEdit.visible.map(\.name) == ["Arugula", "Zinnia"])
        #expect(cache.computeCount == 4)
    }

    @Test("keyboard Delete needs a selection, and must not fire while text is being edited")
    func deleteGate() {
        #expect(!SeedsTableModel.canRequestDelete(selectionCount: 0, isEditingText: false))
        #expect(!SeedsTableModel.canRequestDelete(selectionCount: 2, isEditingText: true))
        #expect(SeedsTableModel.canRequestDelete(selectionCount: 2, isEditingText: false))
    }
}
