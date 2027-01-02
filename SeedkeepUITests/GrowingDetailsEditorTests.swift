// "Edit growing details" on the sample garden (in memory, no CloudKit): closing the sheet discards a typed
// value and only Save keeps it, each with the field still focused. Takes no screenshots. The accessibility
// audit scheme holds this class; run it alone with -only-testing:SeedkeepUITests/GrowingDetailsEditorTests.
import XCTest

@MainActor
final class GrowingDetailsEditorTests: XCTestCase {
    /// Brandywine's depth in the sample garden, in the editor and on the seed screen.
    private static let original = (typed: "0.25", shown: "1/4\"")
    /// Near a common fraction, so a rounded display would hide it.
    private static let corrected = (typed: "0.24", shown: "0.24\"")

    private var driver: AuditDriver!

    func testOnlySaveKeepsAFocusedEdit() throws {
        continueAfterFailure = false
        executionTimeAllowance = 300
        let app = XCUIApplication()
        app.launchArguments = AuditConfiguration.lightDefault.launchArguments
        driver = AuditDriver(app: app, configuration: .lightDefault)
        app.launch()
        defer { app.terminate() }

        // Only the sample garden has this row, so nothing is edited unless it has loaded.
        try driver.selectTab(.seeds)
        try driver.require(driver.element("seeds.row.\(AuditFixture.readinessSeedID)"),
                           "fixture readiness row", timeout: AuditDriver.readinessTimeout)
        let row = driver.element("seeds.row.\(AuditFixture.detailSeedID)")
        _ = row.waitForExistence(timeout: 3)
        try driver.scrollUntilInView(row, "Brandywine", wholly: false)
        try driver.tap(row, "Brandywine")
        try driver.requireScreen(.seedDetail)

        try openEditor(expecting: Self.original.typed)
        try typeDepth(Self.corrected.typed, over: Self.original.typed)
        try driver.tap(driver.element("growingEdit.cancel"), "Cancel")
        try confirmClosed(showing: Self.original.shown)

        try openEditor(expecting: Self.original.typed)
        try typeDepth(Self.corrected.typed, over: Self.original.typed)
        let title = app.navigationBars["Edit growing details"]
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.05, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)),
            withVelocity: .fast, thenHoldForDuration: 0)
        try confirmClosed(showing: Self.original.shown)

        try openEditor(expecting: Self.original.typed)
        try typeDepth(Self.corrected.typed, over: Self.original.typed)
        try driver.tap(driver.element("growingEdit.save"), "Save")
        try confirmClosed(showing: Self.corrected.shown)
        try openEditor(expecting: Self.corrected.typed)
    }

    private var depth: XCUIElement { driver.app.textFields["growingEdit.seed_depth_inches"] }

    private func openEditor(expecting value: String) throws {
        let edit = driver.element("seedDetail.editGrowing")
        try driver.scrollUntilInView(edit, "Edit growing details", wholly: false)
        try driver.tap(edit, "Edit growing details")
        try driver.require(depth, "the seed depth field")
        XCTAssertEqual(depth.value as? String, value)
    }

    /// Replaces the depth and leaves the field focused.
    private func typeDepth(_ new: String, over old: String) throws {
        // The text is right-aligned, so a tap at the trailing edge puts the cursor after it.
        depth.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        try driver.require(driver.app.keyboards.firstMatch, "the keyboard")
        depth.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + new)
        XCTAssertEqual(depth.value as? String, new)
        XCTAssertEqual(depth.value(forKey: "hasKeyboardFocus") as? Bool, true, "the field is still focused")
    }

    /// The sheet has gone and the seed screen shows `depth`.
    private func confirmClosed(showing depth: String) throws {
        XCTAssertTrue(driver.element("growingEdit.cancel").waitForNonExistence(timeout: AuditDriver.screenTimeout))
        // A labelled row is one element: its title, then its value (as the value or after the title).
        let row = driver.app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Seed depth'")).firstMatch
        // On smaller screens the edit button can leave the depth row above the viewport.
        if !row.exists { try driver.scrollPage(.up) }
        try driver.require(row, "the seed depth row")
        let shown = [row.label, row.value as? String ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        XCTAssertEqual(shown, "Seed depth, \(depth)")
    }
}
