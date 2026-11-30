// Header resolution for the Seeds CSV import (Track B). A gardener's own sheet, saved as CSV, names its
// columns its own way ("Seed Name", "Qty", "Location"). This maps each header cell to the column it
// means, through Seedkeep's own spelling, a respelling of it, or a fixed alias table, and lists every
// cell it could not use so the preview can say what was not imported. Pure, like the rest of the import.
import Foundation

extension SeedCSVImport.Column {
    /// The raw value with underscores as spaces, in `SeedCSVImport.headerKey` form (`stored in`).
    var canonicalKey: String { rawValue.replacingOccurrences(of: "_", with: " ") }

    /// The column's name as the app shows it.
    var displayName: String {
        switch self {
        case .name: "Name"
        case .variety: "Variety"
        case .type: "Type"
        case .company: "Company"
        case .year: "Year"
        case .packets: "Packets"
        case .status: "Status"
        case .storedIn: "Stored in"
        case .tags: "Tags"
        case .notes: "Notes"
        }
    }
}

extension SeedCSVImport {
    /// A header cell folded for comparison: `normalized`, then every character that is not a letter or
    /// decimal digit becomes a space, runs of spaces collapse to one, and the ends are trimmed.
    static func headerKey(_ header: String) -> String {
        let spaced = String(normalized(header).map { isLetterOrDigit($0) ? $0 : " " })
        return spaced.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    private static func isLetterOrDigit(_ character: Character) -> Bool {
        character.isLetter
            || character.unicodeScalars.allSatisfy { CharacterSet.decimalDigits.contains($0) }
    }

    /// A header cell holding one of these was joined by a delimiter other than a comma, so it is never
    /// read as a column: "Plant;Name" must not become the "plant name" alias. When two or more of its
    /// parts are column words ("Variety;Qty") and no cell is literally "name", the whole file is refused,
    /// since the rest of the header cannot be trusted either; every file this refuses was refused before
    /// aliases existed, and one with a "Name" column imports as it always has. Inside a comma file only the trimmed cell is checked, so a stray tab
    /// beside "Name" is whitespace; a header with no comma at all is checked untrimmed, so "Name<TAB>"
    /// (a tab-separated file) is refused. Scalars, not characters, so a combining mark can't hide one.
    private static let foreignDelimiters: Set<Unicode.Scalar> = [";", "\t", "|"]

    /// The column a header spelling resolves to, and its rank: 0 Seedkeep's spelling, 1 a respelling,
    /// 2 an alias.
    private static func resolution(of spelled: String) -> (column: Column, rank: Int)? {
        let key = headerKey(spelled)
        if let column = Column(rawValue: normalized(spelled)) { return (column, 0) }
        if let column = Column.allCases.first(where: { $0.canonicalKey == key }) { return (column, 1) }
        if let column = headerAliases[key] { return (column, 2) }
        return nil
    }

    /// Other names spreadsheets use for each column, keyed in `headerKey` form. "Season", "Amount" and
    /// "Count" are deliberately absent: a season column holds words like "Spring", and amount or count
    /// often means seeds, not packets.
    static let headerAliases: [String: Column] = {
        let table: [Column: [String]] = [
            .name: ["seed", "seeds", "seed name", "plant name", "cultivar", "item", "item name"],
            .variety: ["sub variety", "subvariety", "strain"],
            .type: ["crop", "crop type", "plant", "plant type", "category", "kind", "species", "vegetable"],
            .company: ["brand", "source", "supplier", "vendor", "seed company", "seller", "purchased from",
                       "bought from", "from"],
            .year: ["year packed", "packed for", "pack year", "packet year", "year purchased", "purchase year",
                    "year bought"],
            .packets: ["packet", "pkts", "pkt", "qty", "quantity", "number of packets", "no of packets",
                       "of packets"],
            .status: ["state"],
            .storedIn: ["location", "storage", "storage location", "stored", "where", "where stored",
                        "container", "box"],
            .tags: ["tag", "labels", "label"],
            .notes: ["note", "comments", "comment", "remarks", "description"],
        ]
        var aliases: [String: Column] = [:]
        for (column, keys) in table {
            for key in keys {
                precondition(aliases.updateValue(column, forKey: key) == nil, "alias \(key) is listed twice")
            }
        }
        return aliases
    }()

    /// One header cell the import reads.
    struct MappedColumn: Equatable, Sendable {
        /// The cell as the file spells it, trimmed.
        let header: String
        let column: Column
        /// The cell's position in the header record.
        let index: Int
    }

    /// What the header resolved to: the cells read, in file order, and the cells not imported.
    struct ColumnReport: Equatable, Sendable {
        var mapped: [MappedColumn]
        /// Trimmed spellings of every cell not imported, in file order.
        var ignored: [String]

        static let empty = ColumnReport(mapped: [], ignored: [])
    }

    /// Resolves a header record. Throws on the same header text twice, and when no cell can serve as
    /// the seed name (a variety column, then a type column, stands in when there is no name column).
    static func resolveColumns(_ header: Record) throws(FatalError) -> ColumnReport {
        struct Cell {
            let spelled: String
            let index: Int
            let key: String
            /// The column and rank it resolves to: 0 Seedkeep's spelling, 1 a respelling, 2 an alias.
            let resolution: (column: Column, rank: Int)?
        }

        var cells: [Cell] = []
        var seen: Set<String> = []
        var joinedColumnWords = false
        for (index, raw) in header.fields.enumerated() {
            let spelled = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let folded = normalized(spelled)
            guard !folded.isEmpty else { continue }
            guard seen.insert(folded).inserted else {
                throw .duplicateColumn(spelled, line: header.line)
            }
            let checked = header.fields.count == 1 ? raw : spelled
            var resolved = resolution(of: spelled)
            if checked.unicodeScalars.contains(where: foreignDelimiters.contains) {
                let words = checked.unicodeScalars.split(whereSeparator: foreignDelimiters.contains)
                    .filter { resolution(of: String(String.UnicodeScalarView($0))) != nil }
                if words.count >= 2 { joinedColumnWords = true }
                resolved = nil
            }
            cells.append(Cell(spelled: spelled, index: index, key: headerKey(spelled), resolution: resolved))
        }

        if joinedColumnWords, !cells.contains(where: { $0.resolution?.column == .name && $0.resolution?.rank == 0 }) {
            throw .noNameColumn
        }

        // Seedkeep's own export: every cell but one `window` is in Seedkeep's spelling. Its window column
        // is a read-only extra, so it is skipped without being reported.
        let notOwnSpelling = cells.filter { $0.resolution?.rank != 0 }
        let silentWindow = notOwnSpelling.count == 1 && notOwnSpelling[0].key == "window"
            ? notOwnSpelling[0].index : nil

        // The lowest rank holds each column; on a tie the earlier cell holds it.
        var holders: [Column: Cell] = [:]
        for cell in cells {
            guard let (column, rank) = cell.resolution else { continue }
            if let holder = holders[column], let held = holder.resolution, held.rank <= rank { continue }
            holders[column] = cell
        }

        var mapped = holders.map { MappedColumn(header: $0.value.spelled, column: $0.key, index: $0.value.index) }
        let mappedIndexes = Set(mapped.map(\.index))
        let ignored = cells
            .filter { !mappedIndexes.contains($0.index) && $0.index != silentWindow }
            .map(\.spelled)

        if holders[.name] == nil {
            guard let standIn = mapped.firstIndex(where: { $0.column == .variety })
                ?? mapped.firstIndex(where: { $0.column == .type }) else {
                throw .noNameColumn
            }
            let cell = mapped[standIn]
            mapped[standIn] = MappedColumn(header: cell.header, column: .name, index: cell.index)
        }

        mapped.sort { $0.index < $1.index }
        return ColumnReport(mapped: mapped, ignored: ignored)
    }

    /// True when the header's one filled cell is anything but Seedkeep's "name", and the first
    /// data record fills two or more cells: the shape of a title such as "Seeds" (often padded with
    /// commas) above the real header row. Read on, the title would be the name column and the real
    /// header row a seed, so the caller refuses the file. Every file this refuses was refused before
    /// aliases existed; a one-column "name" header keeps importing as it always has. Full title-row
    /// detection (a title of several cells, or above a one-column header) is a 1.1 item.
    static func isTitleRow(_ header: Record, before first: Record) -> Bool {
        func filledCells(_ record: Record) -> [String] {
            record.fields.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        let title = filledCells(header)
        return title.count == 1 && normalized(title[0]) != Column.name.rawValue && filledCells(first).count >= 2
    }
}
