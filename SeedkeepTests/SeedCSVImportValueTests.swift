import Testing
@testable import Seedkeep
import SeedkeepKit

@Suite("Seeds CSV import — lenient values")
struct SeedCSVImportValueTests {
    @Test("counts", arguments: [
        ("3", 3), ("0", 0), (" 4 ", 4), ("2 pkts", 2), ("2 Packets", 2), ("1 pkt.", 1), ("x3", 3), ("× 3 packs", 3),
    ])
    func counts(raw: String, expected: Int) { #expect(SeedCSVImport.lenientCount(raw) == expected) }

    @Test("cells that are not clearly one packet count",
          arguments: ["2.5", "1/2", "-1", "- 2", "none", "1,000", "50 seeds", "2 pkts of 50", "~5", "12 (opened)", ""])
    func notCounts(raw: String) { #expect(SeedCSVImport.lenientCount(raw) == nil) }

    @Test("a final dot only after a unit word; unit words are ASCII", arguments: ["3.", "0.", "3 .", "x3.", "2 p\u{212A}ts"])
    func notCountsStrict(raw: String) { #expect(SeedCSVImport.lenientCount(raw) == nil) }

    @Test("a year cell's other numbers are at most two digits", arguments: ["2024 12345", "2024 123", "123/2024"])
    func notYearsStrict(raw: String) { #expect(SeedCSVImport.lenientYear(raw) == nil) }

    @Test("years", arguments: [("2024", 2024), ("2023-24", 2023), ("2023/24", 2023), ("3/15/2023", 2023), ("2023-03-15", 2023)])
    func years(raw: String, expected: Int) { #expect(SeedCSVImport.lenientYear(raw) == expected) }

    @Test("cells that are not clearly one year",
          arguments: ["2023/2024", "'23", "1899", "2101", "20x5", "20x4", "12024", "-2023", "Packed for 2025", "2024 lot 1234", ""])
    func notYears(raw: String) { #expect(SeedCSVImport.lenientYear(raw) == nil) }

    @Test("status words")
    func statuses() {
        #expect(SeedCSVImport.lenientStatus("Active") == .active)
        #expect(SeedCSVImport.lenientStatus("Have") == .active)
        #expect(SeedCSVImport.lenientStatus("In stock") == .active)
        #expect(SeedCSVImport.lenientStatus("Wish List") == .wishlist)
        #expect(SeedCSVImport.lenientStatus("to buy") == .wishlist)
        #expect(SeedCSVImport.lenientStatus("Home-saved") == .saved)
        #expect(SeedCSVImport.lenientStatus("Used up") == .archived)
        #expect(SeedCSVImport.lenientStatus("out of stock") == .archived)
        #expect(SeedCSVImport.lenientStatus("gone") == nil)
        #expect(SeedCSVImport.lenientStatus("maybe") == nil)
    }

    @Test("a status cell with other marks, or the bare word used, is not a status",
          arguments: ["Out of stock?", "used?", "~out", "(yes)", "Y.", "Used", "active?"])
    func notStatuses(raw: String) { #expect(SeedCSVImport.lenientStatus(raw) == nil) }

    @Test("a messy sheet imports its readable rows and reports the rest")
    func messySheet() throws {
        let file = try SeedCSVImport.parse("""
        Seed Name,Crop,Qty,Year Purchased,Status,Price
        Brandywine,Tomato,2 pkts,3/15/2023,active,3.50
        Genovese,Basil,2.5,2024,wishlist,2.00
        Sungold,Tomato,1,2023/2024,active,4.00

        """)
        #expect(file.rows.map(\.name) == ["Brandywine"])
        #expect(file.rows.first?.packets == 2)
        #expect(file.rows.first?.year == 2023)
        #expect(file.errorRowCount == 2)
        #expect(file.issues.map(\.column) == ["Qty", "Year Purchased"])
        #expect(file.columns.ignored == ["Price"])
    }
}
