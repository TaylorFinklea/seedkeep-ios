import Testing
@testable import Seedkeep

/// Deleting a bed, a planting or a seed also deletes the planting events and journal entries linked to
/// it (`HouseholdCascade`). The dialogs must say so, not promise that history stays.
@MainActor
@Suite("Delete dialogs describe the cascade")
struct DeleteCopyTests {
    @Test("no delete message claims that linked history stays")
    func noFalseReassurance() {
        let messages = [DeleteCopy.bedFooter, DeleteCopy.bedConfirm, DeleteCopy.seedConfirm,
                        DeleteCopy.seedsConfirm(count: 1), DeleteCopy.seedsConfirm(count: 3)]
        for text in messages {
            #expect(text.contains("planting events"))
            #expect(text.contains("journal entries"))
            #expect(!text.contains("stick around"))
            #expect(!text.contains("entries stay"))
        }
        #expect(DeleteCopy.plantingConfirm.contains("linked journal entries"))
        #expect(SquareDetails.deleteMessage == DeleteCopy.plantingConfirm)
    }

    @Test("each dialog names the keep-it status the way its own picker labels it")
    func archiveLabels() {
        #expect(DeleteCopy.seedConfirm.contains("status to Archive instead"))
        #expect(DeleteCopy.seedsConfirm(count: 1).contains("status to Archived instead"))
        #expect(DeleteCopy.seedsConfirm(count: 2).contains("status to Archived instead"))
        #expect(SeedsTableModel.stateLabel("archived") == "Archived")
    }

    @Test("the table message matches the number of seeds")
    func seedsCount() {
        #expect(DeleteCopy.seedsConfirm(count: 1).hasPrefix("Deletes this seed"))
        #expect(DeleteCopy.seedsConfirm(count: 2).hasPrefix("Deletes these seeds"))
    }
}
