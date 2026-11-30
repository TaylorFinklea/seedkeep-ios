import Foundation
import Testing
@testable import Seedkeep

@Suite("Seeds CSV import — header resolution")
struct SeedCSVImportHeaderTests {
    private static func report(_ header: String) throws -> SeedCSVImport.ColumnReport {
        try SeedCSVImport.parse(header + "\n").columns
    }
    private static func pairs(_ r: SeedCSVImport.ColumnReport) -> [String] {
        r.mapped.map { "\($0.header)=\($0.column.rawValue)" }
    }

    @Test("header keys fold case, punctuation and spacing")
    func keys() {
        #expect(SeedCSVImport.headerKey(" Stored_In ") == "stored in")
        #expect(SeedCSVImport.headerKey("# of Packets") == "of packets")
        #expect(SeedCSVImport.headerKey("Qty.") == "qty")
        #expect(SeedCSVImport.headerKey("Year  Purchased:") == "year purchased")
    }

    @Test("Seedkeep's own export header resolves as before, and window is silent")
    func ownExport() throws {
        let r = try Self.report("name,variety,type,company,year,packets,status,stored_in,tags,notes,window")
        #expect(r.mapped.map(\.column) == [.name, .variety, .type, .company, .year, .packets, .status, .storedIn, .tags, .notes])
        #expect(r.ignored.isEmpty)
        #expect(try SeedCSVImport.parse("name,variety,company,year\nA,,B,2024\n").matchingEnabled)
    }

    @Test("common spreadsheet headers resolve through aliases")
    func aliases() throws {
        let r = try Self.report("Seed Name,Crop,Source,Year Purchased,Qty,Location,Comments")
        #expect(Self.pairs(r) == ["Seed Name=name", "Crop=type", "Source=company",
                                  "Year Purchased=year", "Qty=packets", "Location=stored_in", "Comments=notes"])
        #expect(r.ignored.isEmpty)
    }

    @Test("unknown columns are listed in file order; a foreign window column is listed too")
    func ignored() throws {
        #expect(try Self.report("Seed,Price,Germ %,Window,Days to Maturity").ignored == ["Price", "Germ %", "Window", "Days to Maturity"])
        let season = try SeedCSVImport.parse("Name,Season\nTomato,Spring\n")
        #expect(season.columns.ignored == ["Season"])
        #expect(season.rows.count == 1)
        #expect(season.issues.isEmpty)
    }

    @Test("Seedkeep's spelling beats a respelling, which beats an alias; ties go to the first")
    func conflicts() throws {
        let alias = try Self.report("Name,Qty,Price,Packets")
        #expect(Self.pairs(alias) == ["Name=name", "Packets=packets"])
        #expect(alias.ignored == ["Qty", "Price"])
        let first = try Self.report("Name,Qty,Quantity")
        #expect(Self.pairs(first) == ["Name=name", "Qty=packets"])
        #expect(first.ignored == ["Quantity"])
        let own = try Self.report("name,Stored In,stored_in")
        #expect(Self.pairs(own) == ["name=name", "stored_in=stored_in"])
        #expect(own.ignored == ["Stored In"])
    }

    @Test("with no name column, variety and then type stand in for it")
    func promotion() throws {
        #expect(Self.pairs(try Self.report("Crop,Variety,Source")) == ["Crop=type", "Variety=name", "Source=company"])
        #expect(Self.pairs(try Self.report("Plant,Source,Qty")) == ["Plant=name", "Source=company", "Qty=packets"])
        let file = try SeedCSVImport.parse("Crop,Variety\nTomato,Brandywine\n")
        #expect(file.rows.first?.name == "Brandywine")
        #expect(file.rows.first?.type == "Tomato")
        #expect(file.rows.first?.variety == "")
        #expect(!file.matchingEnabled)
    }

    @Test("a file with no usable name column is refused: no name, a title row, or semicolons")
    func noName() {
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Source,Year\nA,2024\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("My Seeds 2026\nName,Qty\nBasil,2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Name;Qty\nBasil;2\n") }
    }

    @Test("a respelling beats an alias and ties go to the first; values come from the holder")
    func respellingBeatsAlias() throws {
        let file = try SeedCSVImport.parse("Name,Location,Stored In,Stored-In\nBasil,Drawer,Box,Shelf\n")
        #expect(Self.pairs(file.columns) == ["Name=name", "Stored In=stored_in"])
        #expect(file.columns.mapped.map(\.index) == [0, 2])
        #expect(file.columns.ignored == ["Location", "Stored-In"])
        #expect(file.rows.first?.storedIn == "Box")
    }

    @Test("header keys keep only letters and decimal digits")
    func keyDigits() {
        #expect(SeedCSVImport.headerKey("Name½") == "name")
        #expect(SeedCSVImport.headerKey("Year 2") == "year 2")
    }

    @Test("a semicolon or tab file is refused even when its joined header reads as an alias")
    func otherDelimiters() {
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Plant;Name\nTomato;Brandywine\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seed;Name\nBasil;2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Plant\tName\nTomato\tBrandywine\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Name\t\nBasil\t2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Plant|Name\nTomato|Brandywine\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seed, Variety;Qty\nTomato, Brandywine;2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seed;\u{0301}Name\nBasil;2\n") }
    }

    @Test("a comma file with one header cell holding a semicolon just ignores that cell")
    func semicolonInOneHeader() throws {
        let file = try SeedCSVImport.parse("Name,Notes; misc\nBasil,x\n")
        #expect(Self.pairs(file.columns) == ["Name=name"])
        #expect(file.columns.ignored == ["Notes; misc"])
        #expect(file.rows.map(\.name) == ["Basil"])
        let words = try SeedCSVImport.parse("Name,Notes; Comments,Qty\nBasil,x,2\n")
        #expect(Self.pairs(words.columns) == ["Name=name", "Qty=packets"])
        #expect(words.columns.ignored == ["Notes; Comments"])
        let named = try SeedCSVImport.parse("Source; Notes, Name\nBaker; sunny, Basil\n")
        #expect(named.rows.map(\.name) == ["Basil"])
        let quoted = try SeedCSVImport.parse("Name,\"Price; Variety,Company\"\nBasil,x\n")
        #expect(quoted.columns.ignored == ["Price; Variety,Company"])
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seed,Variety;\u{0301}Qty\nTomato,Brandywine;2\n") }
        #expect(throws: SeedCSVImport.FatalError.duplicateColumn("NAME", line: 1)) { try SeedCSVImport.parse("Variety;Qty,Name,NAME\nA;2,Basil,Basil\n") }
    }

    @Test("a stray tab beside a header in a comma file is only whitespace")
    func strayTab() throws {
        let file = try SeedCSVImport.parse("\tName,Variety\t,Company,Year\nBasil,Genovese,Baker,2024\n")
        #expect(Self.pairs(file.columns) == ["Name=name", "Variety=variety", "Company=company", "Year=year"])
        #expect(file.rows.first?.name == "Basil")
        #expect(file.matchingEnabled)
    }

    @Test("the no-name message says what to check")
    func noNameMessage() {
        let message = SeedCSVImport.FatalError.noNameColumn.message
        #expect(message.contains("first row holds the column names"))
        #expect(message.contains("separated by commas"))
        #expect(message.contains("“Name”, “Seed” or “Variety”"))
    }

    @Test("a title row that reads as an alias is refused, padded or not")
    func aliasTitleRow() {
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,\nName,Qty\nBasil,2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,,,\nSeed,Crop,Source,Qty\nBrandywine,Tomato,Baker,2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds\nName,Qty\nBasil,2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,\nName,Season\nTomato,Spring\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,\nName,Price\nBasil,3\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,\nSKU,Name\nB23,Basil\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Name:,\nName,Qty\nBasil,2\n") }
        #expect(throws: SeedCSVImport.FatalError.noNameColumn) { try SeedCSVImport.parse("Seeds,,\nName,Qty,Qty\nBasil,2,3\n") }
    }

    @Test("a first seed whose cells happen to be column words still imports")
    func firstRowLikeWords() throws {
        let file = try SeedCSVImport.parse("Name,Location\nSeed,Box\n")
        #expect(file.rows.map(\.name) == ["Seed"])
        #expect(file.rows.first?.storedIn == "Box")
        let unknown = try SeedCSVImport.parse("Name,Price\nSeed,Box\nBasil,Shed\n")
        #expect(unknown.rows.map(\.name) == ["Seed", "Basil"])
        let packaging = try SeedCSVImport.parse("Name,Packaging\nSeed,Box\nBasil,Envelope\n")
        #expect(packaging.rows.map(\.name) == ["Seed", "Basil"])
        let single = try SeedCSVImport.parse("Seeds,\nBasil,\nTomato,\n")
        #expect(single.rows.map(\.name) == ["Basil", "Tomato"])
        let extra = try SeedCSVImport.parse("name,,\nBasil,Genovese,\n")
        #expect(extra.rows.map(\.name) == ["Basil"])
        let comma = try SeedCSVImport.parse("Name\nBasil, Genovese\nDill\n")
        #expect(comma.rows.map(\.name) == ["Dill"])
        #expect(comma.errorRowCount == 1)
    }

    @Test("only a lone window column beside Seedkeep's spellings is silent")
    func twoWindows() throws {
        #expect(try Self.report("name,window,Window!").ignored == ["window", "Window!"])
        #expect(try Self.report("name,variety,window").ignored.isEmpty)
    }

    @Test("the same header text twice is still refused")
    func duplicates() {
        #expect(throws: SeedCSVImport.FatalError.duplicateColumn("NAME", line: 1)) { try SeedCSVImport.parse("Name,NAME\nA,B\n") }
    }
}
