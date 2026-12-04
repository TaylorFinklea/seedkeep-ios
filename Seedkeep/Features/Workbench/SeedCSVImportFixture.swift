// A bundled CSV for sample-garden screenshots of the import preview (R4, slice C). DEBUG builds only:
// the whole file is compiled out of Release. Launch with `-SeedkeepFixture -SeedkeepCSVImportFixture`
// and the first Seeds screen opens the preview of `csv` once, without the Files picker. Add
// `-SeedkeepCSVImportAliasFixture` to preview `aliasCSV` instead (a sheet with its own headers).
#if DEBUG
import Foundation

enum SeedCSVImportFixture {
    static let launchArgument = "-SeedkeepCSVImportFixture"

    /// Against the sample garden: two updates (Brandywine's packets, Genovese's notes), two new seeds,
    /// a new location ("Seed fridge"), and one row with a bad year.
    static let csv = """
    name,variety,type,company,year,packets,status,stored_in,tags,notes
    Brandywine,,Tomato,Baker Creek,2025,3,active,Seed box,Heirloom,Save seed from the best fruit.
    Genovese,,Basil,Johnny's,2026,2,active,Garage shelf,,Pinch the flowers early.
    Moon and Stars,,Watermelon,Baker Creek,2024,1,wishlist,Seed fridge,Heirloom; Trial,
    Cosmos Sensation,,Cosmos,,2025,2,active,Seed box,Cut flower; Pollinator,
    Mystery packet,,,,20x5,,,,,

    """

    static var data: Data { Data(csv.utf8) }

    static let aliasLaunchArgument = "-SeedkeepCSVImportAliasFixture"

    /// A gardener's own sheet: six renamed columns, two not imported (Price, Germ %). Its Variety column
    /// gives it all four of name, variety, company and year, so Brandywine updates the sample garden's
    /// seed and the preview shows no "every row will be added" warning.
    static let aliasCSV = """
    Seed Name,Variety,Crop,Source,Year Purchased,Qty,Location,Price,Germ %
    Brandywine,,Tomato,Baker Creek,3/15/2025,3 pkts,Seed box,3.50,85
    Moon and Stars,,Watermelon,Baker Creek,2024,1,Seed fridge,4.00,
    Sugar Ann,Snap,Pea,Johnny's,2026,2 packets,Seed box,3.25,90

    """

    /// The alias sheet when its argument is present (added to `launchArgument`, never alone), else `csv`.
    static func data(arguments: [String]) -> Data {
        arguments.contains(aliasLaunchArgument) ? Data(aliasCSV.utf8) : data
    }

    @MainActor private static var consumed = false

    /// True once per launch, in sample-garden mode with the launch argument.
    @MainActor
    static func consumeRequest(arguments: [String], isSampleGarden: Bool) -> Bool {
        guard isSampleGarden, arguments.contains(launchArgument), !consumed else { return false }
        consumed = true
        return true
    }
}
#endif
