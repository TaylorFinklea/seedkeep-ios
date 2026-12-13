// Filter, search, count, sort and selection rules for the Seeds table (redesign R1, slice B).
// Pure functions over `SeedTableRow`, so the rules are testable without a window or a store.
import Foundation
import SeedkeepKit

/// The lifecycle tabs. Raw values match `SeedState`, so a tab maps straight to a stored state.
enum SeedStateFilter: String, CaseIterable, Identifiable, Sendable {
    case all, active, wishlist, saved, archived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .active: return "Active"
        case .wishlist: return "Wishlist"
        case .saved: return "Saved"
        case .archived: return "Archived"
        }
    }

    /// The `SeedState` raw value this tab shows, or nil for All.
    var stateRaw: String? {
        self == .all ? nil : rawValue
    }
}

/// What the table shows: one lifecycle tab, an optional type, and search text.
struct SeedsFilter: Equatable, Sendable {
    var stateTab: SeedStateFilter = .all
    var type: String?
    var search: String = ""

    func matches(_ row: SeedTableRow) -> Bool {
        if let raw = stateTab.stateRaw, row.state != raw { return false }
        if let type, row.type != type { return false }
        return Self.matchesSearch(row, query: search)
    }

    /// Case-insensitive match against name, variety, company, type and notes.
    static func matchesSearch(_ row: SeedTableRow, query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        return [row.name, row.variety, row.company, row.type, row.notes].contains {
            $0.localizedCaseInsensitiveContains(trimmed)
        }
    }
}

/// The columns that can sort, keyed to the same key paths the `Table` columns use.
enum SeedsSortField: CaseIterable {
    case name, variety, type, company, year, packets, state, location, tags, window

    var keyPath: PartialKeyPath<SeedTableRow> {
        switch self {
        case .name: return \SeedTableRow.name
        case .variety: return \SeedTableRow.variety
        case .type: return \SeedTableRow.type
        case .company: return \SeedTableRow.company
        case .year: return \SeedTableRow.yearSortKey
        case .packets: return \SeedTableRow.packets
        case .state: return \SeedTableRow.state
        case .location: return \SeedTableRow.locationName
        case .tags: return \SeedTableRow.tagsText
        case .window: return \SeedTableRow.verdictLabel
        }
    }

    /// Whether the column sorts as text (natural, case-insensitive order) or as a number.
    var isNumeric: Bool {
        self == .year || self == .packets
    }

    /// The text sort value for a row, or nil when the field is blank (blank always sorts last).
    func text(_ row: SeedTableRow) -> String? {
        let value: String
        switch self {
        case .name: value = row.name
        case .variety: value = row.variety
        case .type: value = row.type
        case .company: value = row.company
        case .state: value = row.state
        case .location: value = row.locationName
        case .tags: value = row.tagsText
        case .window: value = row.verdictLabel
        case .year, .packets: return nil
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value
    }

    /// The numeric sort value for a row, or nil when the field is blank (blank always sorts last).
    func number(_ row: SeedTableRow) -> Int? {
        switch self {
        case .year: return row.year
        case .packets: return row.packets
        default: return nil
        }
    }
}

struct SeedsTableTypeGroup: Identifiable, Sendable {
    let rawType: String?
    let rows: [SeedTableRow]

    var id: String { rawType.map { "typed:\($0)" } ?? "untyped" }
    var title: String { rawType ?? "Untyped" }
}

enum SeedsTableModel {
    /// Most recently updated rows first, with a stable id tie-break.
    static func recentFirst(_ rows: [SeedTableRow]) -> [SeedTableRow] {
        rows.sorted {
            if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
            return $0.id < $1.id
        }
    }

    /// Groups by trimmed type without merging case-distinct types. Blank types, and a type that is
    /// literally "Untyped", share the last group, as the card grid did.
    static func groupedByType(_ rows: [SeedTableRow]) -> [SeedsTableTypeGroup] {
        let buckets = Dictionary(grouping: rows) { row in
            let trimmed = row.type.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty || trimmed == "Untyped" ? nil : trimmed
        }
        return buckets.map { type, groupedRows in
            SeedsTableTypeGroup(rawType: type, rows: recentFirst(groupedRows))
        }.sorted { lhs, rhs in
            if lhs.rawType == nil { return false }
            if rhs.rawType == nil { return true }
            let comparison = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if comparison != .orderedSame { return comparison == .orderedAscending }
            return lhs.title < rhs.title
        }
    }

    /// Counts for the compact Seeds subtitle.
    static func libraryCounts(_ rows: [SeedTableRow]) -> (total: Int, active: Int) {
        (rows.count, rows.filter { $0.state == SeedStateFilter.active.rawValue }.count)
    }

    /// Per-state counts for the compact Seeds filter: the search applies, the state and type
    /// filters don't, so each option shows how many matches it would list.
    static func libraryStateCounts(_ rows: [SeedTableRow], search: String) -> [SeedStateFilter: Int] {
        counts(rows, filter: SeedsFilter(stateTab: .all, type: nil, search: search))
    }

    /// Name ascending, the table's first sort.
    static var defaultSortOrder: [KeyPathComparator<SeedTableRow>] {
        [KeyPathComparator(\SeedTableRow.name, order: .forward)]
    }

    static func filtered(_ rows: [SeedTableRow], _ filter: SeedsFilter) -> [SeedTableRow] {
        rows.filter { filter.matches($0) }
    }

    /// Sorts explicitly, the way the table shows rows. Blanks sort last in both directions, and
    /// ties break by id, so the order is deterministic. Comparators whose key path is not a
    /// sortable column are ignored.
    static func sorted(
        _ rows: [SeedTableRow],
        using comparators: [KeyPathComparator<SeedTableRow>]
    ) -> [SeedTableRow] {
        let keys: [(field: SeedsSortField, order: SortOrder)] = comparators.compactMap { comparator in
            guard let field = SeedsSortField.allCases.first(where: { $0.keyPath == comparator.keyPath }) else {
                return nil
            }
            return (field: field, order: comparator.order)
        }

        // Snapshot every key once, into one typed array per column, and sort row indices. The
        // comparator then only indexes arrays: no enum boxing, no per-row key arrays, and no
        // re-bridging. Text keys are stored as `NSString` so each `localizedStandardCompare` runs
        // on a Foundation string instead of bridging a Swift string on every comparison.
        let columns: [SortColumn] = keys.map { key in
            if key.field.isNumeric {
                return SortColumn(forward: key.order == .forward, texts: [], numbers: rows.map(key.field.number))
            }
            let texts = rows.map { row in key.field.text(row).map { NSString(string: $0) } }
            return SortColumn(forward: key.order == .forward, texts: texts, numbers: [])
        }
        let ids = rows.map(\.id)

        var order = Array(rows.indices)
        order.sort { lhs, rhs in
            for column in columns {
                let ordering: ComparisonResult
                if column.texts.isEmpty {
                    switch (column.numbers[lhs], column.numbers[rhs]) {
                    case (nil, nil): continue
                    case (nil, _?): return false
                    case (_?, nil): return true
                    case let (left?, right?):
                        if left == right { continue }
                        ordering = left < right ? .orderedAscending : .orderedDescending
                    }
                } else {
                    switch (column.texts[lhs], column.texts[rhs]) {
                    case (nil, nil): continue
                    case (nil, _?): return false
                    case (_?, nil): return true
                    case let (left?, right?):
                        ordering = left.localizedStandardCompare(right as String)
                        if ordering == .orderedSame { continue }
                    }
                }
                return column.forward ? ordering == .orderedAscending : ordering == .orderedDescending
            }
            return ids[lhs] < ids[rhs]
        }
        return order.map { rows[$0] }
    }

    /// One sort key's values, snapshotted per row. Exactly one of `texts` and `numbers` is filled
    /// (both are empty when there are no rows, which never reaches the comparator).
    private struct SortColumn {
        let forward: Bool
        let texts: [NSString?]
        let numbers: [Int?]
    }

    /// Counts for each lifecycle tab. The counts ignore the tab itself but honour the search and
    /// type, so each tab shows how many seeds it would reveal.
    static func counts(_ rows: [SeedTableRow], filter: SeedsFilter) -> [SeedStateFilter: Int] {
        var base = filter
        base.stateTab = .all
        var result: [SeedStateFilter: Int] = [:]
        for tab in SeedStateFilter.allCases { result[tab] = 0 }
        for row in rows where base.matches(row) {
            result[.all, default: 0] += 1
            if let tab = SeedStateFilter.allCases.first(where: { $0.stateRaw == row.state }) {
                result[tab, default: 0] += 1
            }
        }
        return result
    }

    /// Distinct, non-empty types, sorted for the type menu.
    static func typeOptions(_ rows: [SeedTableRow]) -> [String] {
        let types = Set(rows.map(\.type).filter { !$0.isEmpty })
        return types.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Keeps only selected ids that are still live. Pass the household's rows, not the visible
    /// ones, so a seed hidden by a filter stays selected.
    static func pruned(_ selection: Set<String>, liveIDs: Set<String>) -> Set<String> {
        selection.intersection(liveIDs)
    }

    /// The filter after revealing `row`: each criterion that would hide it is cleared, and the
    /// others stay as they are.
    static func revealing(_ row: SeedTableRow, from filter: SeedsFilter) -> SeedsFilter {
        var result = filter
        if let raw = result.stateTab.stateRaw, row.state != raw {
            result.stateTab = .all
        }
        if let type = result.type, row.type != type {
            result.type = nil
        }
        if !SeedsFilter.matchesSearch(row, query: result.search) {
            result.search = ""
        }
        return result
    }

    /// The rows to export: the selected seeds if any are selected (in table order), otherwise the
    /// current filtered and sorted rows.
    static func exportRows(
        rows: [SeedTableRow],
        filter: SeedsFilter,
        selection: Set<String>,
        sortOrder: [KeyPathComparator<SeedTableRow>]
    ) -> [SeedTableRow] {
        if !selection.isEmpty {
            return sorted(rows.filter { selection.contains($0.id) }, using: sortOrder)
        }
        return sorted(filtered(rows, filter), using: sortOrder)
    }

    /// Display label for a stored state raw value.
    static func stateLabel(_ raw: String) -> String {
        SeedStateFilter(rawValue: raw)?.title ?? raw.capitalized
    }
}

/// What revealing a seed should do, given the rows loaded so far.
enum SeedRevealOutcome: Equatable {
    case found(SeedTableRow)
    /// No rows are loaded yet, so the request waits for them.
    case pending
    /// Rows are loaded and this seed is not among them (deleted, or another household's).
    case missing
}

extension SeedsTableModel {
    static func revealOutcome(for seedID: String, in rows: [SeedTableRow]) -> SeedRevealOutcome {
        if let row = rows.first(where: { $0.id == seedID }) {
            return .found(row)
        }
        return rows.isEmpty ? .pending : .missing
    }

    /// The selection with an edited or revealed seed included. Other selected seeds stay selected.
    static func selectionAfterEdit(_ selection: Set<String>, seedID: String) -> Set<String> {
        selection.union([seedID])
    }

    /// The keyboard Delete (table focus on Mac) acts only with a selection and outside text editing.
    /// The bulk bar's Delete button is not gated by this, since clicking it moves focus.
    static func canRequestDelete(selectionCount: Int, isEditingText: Bool) -> Bool {
        selectionCount > 0 && !isEditingText
    }
}

/// What the Seeds table derives from its rows: the filtered and sorted rows, the tab counts and the
/// type menu.
struct SeedsTableDerived {
    let visible: [SeedTableRow]
    let counts: [SeedStateFilter: Int]
    let typeOptions: [String]
}

/// Keeps the last derived rows so a body pass that changes neither the rows, the filter nor the
/// sort (a selection click, a draft keystroke, an undo-state bump) doesn't filter and sort again.
/// Not observable on purpose: it is a memo the view fills in while it renders.
@MainActor
final class SeedsTableDerivedCache {
    private var lastRows: [SeedTableRow]?
    private var lastFilter = SeedsFilter()
    private var lastSortOrder: [KeyPathComparator<SeedTableRow>] = []
    private var lastDerived: SeedsTableDerived?
    /// How many times the rows were actually filtered and sorted (for tests).
    private(set) var computeCount = 0

    func derived(
        _ rows: [SeedTableRow],
        filter: SeedsFilter,
        sortOrder: [KeyPathComparator<SeedTableRow>]
    ) -> SeedsTableDerived {
        // Array equality returns at once when both share storage, which is the common case: the
        // shell hands the same rows to every body pass until the data changes.
        if let lastDerived, filter == lastFilter, sortOrder == lastSortOrder, rows == lastRows {
            return lastDerived
        }
        let typeOptions: [String]
        if let lastDerived, rows == lastRows {
            typeOptions = lastDerived.typeOptions
        } else {
            typeOptions = SeedsTableModel.typeOptions(rows)
        }
        let derived = SeedsTableDerived(
            visible: SeedsTableModel.sorted(SeedsTableModel.filtered(rows, filter), using: sortOrder),
            counts: SeedsTableModel.counts(rows, filter: filter),
            typeOptions: typeOptions
        )
        computeCount += 1
        lastRows = rows
        lastFilter = filter
        lastSortOrder = sortOrder
        lastDerived = derived
        return derived
    }
}
