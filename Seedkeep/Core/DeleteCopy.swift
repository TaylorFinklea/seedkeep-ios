// What the delete dialogs say. Deleting a bed, a planting or a seed also deletes the planting events
// and journal entries linked to it, on every device in the garden (`HouseholdCascade`), so the
// dialogs name that loss instead of promising the history stays. The keep-it option is labelled
// "Archive" in the Seed Detail status picker and "Archived" in the table's status menus.
enum DeleteCopy {
    static let bedFooter = "Deleting a bed also deletes its planting events and linked journal entries, for everyone in this garden."
    static let bedConfirm = "Deletes this bed for everyone in this garden, with its planting events and the journal entries linked to it. This can't be undone."
    static let plantingConfirm = "Deletes this planting for everyone in this garden, with its notes, done state and linked journal entries. Other plantings in the square stay."
    static let seedConfirm = "Deletes this seed for everyone in this garden, with its planting events and the journal entries linked to it. To keep that history, change the seed's status to Archive instead."

    /// The Seeds table's confirmation for one or more seeds.
    static func seedsConfirm(count: Int) -> String {
        if count == 1 {
            return "Deletes this seed for everyone in this garden, with its planting events and the journal entries linked to it. This can't be undone. To keep that history, change its status to Archived instead."
        }
        return "Deletes these seeds for everyone in this garden, with their planting events and the journal entries linked to them. This can't be undone. To keep that history, change their status to Archived instead."
    }
}
