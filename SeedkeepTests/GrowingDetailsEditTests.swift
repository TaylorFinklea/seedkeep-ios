import CloudKit
import Foundation
import SwiftData
import Testing
@testable import Seedkeep
import SeedkeepCloudKit
import SeedkeepKit

/// "Edit growing details": the draft, the JSON it changes and the guarded save. All data is synthetic.
struct GrowingDetailsFormTests {
    private static let us = Locale(identifier: "en_US")
    private static let german = Locale(identifier: "de_DE")

    private static func form(_ json: String?, locale: Locale = us) throws -> GrowingDetailsForm {
        GrowingDetailsForm(stored: try GrowingInfoDocument(json).snapshot, locale: locale)
    }

    private static func invalidFields(_ form: GrowingDetailsForm) -> Set<GrowingInfoSnapshot.NumberFact> {
        guard case .invalid(let errors) = form.outcome() else { return [] }
        return Set(errors.keys)
    }

    private static func saved(_ form: GrowingDetailsForm, over json: String?) throws -> String? {
        guard case .changes(let changes) = form.outcome() else { return nil }
        return try GrowingInfoDocument(json).applying(changes)
    }

    @Test("an empty seed starts unknown and takes all ten facts")
    func emptySeedTakesEveryFact() throws {
        var form = try Self.form(nil)
        #expect(form.words.isEmpty && form.numbers.isEmpty)
        #expect(form.outcome() == .changes([:]))
        form.words = [.sun: "partial", .frostTolerance: "half_hardy", .sowMethod: "either"]
        form.numbers = [
            .seedDepth: "0.125", .plantSpacing: "18", .rowSpacing: " 36 ", .maturityMin: "60", .maturityMax: "80",
            .soilTempMin: "60", .soilTempMax: "85",
        ]
        let json = try Self.saved(form, over: nil)
        #expect(try GrowingInfoDocument(json).snapshot == GrowingInfoSnapshot(
            sun_requirement: "partial", frost_tolerance: "half_hardy", sow_method: "either", seed_depth_inches: 0.125,
            days_to_maturity_min: 60, days_to_maturity_max: 80, soil_temp_min_f: 60, soil_temp_max_f: 85,
            plant_spacing_inches: 18, row_spacing_inches: 36))
    }

    @Test("a stored seed shows its facts, and an untouched or retyped draft changes nothing")
    func untouchedDraftChangesNothing() throws {
        var form = try Self.form(#"{"sun_requirement":"full","seed_depth_inches":0.25,"row_spacing_inches":1200}"#)
        #expect(form.words == [.sun: "full"])
        #expect(form.numbers == [.seedDepth: "0.25", .rowSpacing: "1200"])
        #expect(form.outcome() == .changes([:]))
        form.numbers[.seedDepth] = "0.250"
        form.numbers[.plantSpacing] = "  "
        #expect(form.outcome() == .changes([:]))
    }

    @Test("blank and Unknown remove a fact, never store zero, and keep the other facts")
    func clearingRemovesFacts() throws {
        let json = #"{"sun_requirement":"full","days_to_maturity_min":60,"days_to_maturity_max":80,"viability_years":4}"#
        var form = try Self.form(json)
        form.words[.sun] = nil
        form.numbers[.maturityMin] = ""
        #expect(try Self.saved(form, over: json) == #"{"days_to_maturity_max":80,"viability_years":4}"#)
        // The last fact leaves an empty object, so the removal still syncs as a value.
        var last = try Self.form(#"{"plant_spacing_inches":18}"#)
        last.numbers[.plantSpacing] = ""
        #expect(try Self.saved(last, over: #"{"plant_spacing_inches":18}"#) == "{}")
    }

    @Test("members the edit doesn't touch keep their exact text")
    func untouchedMembersAreByteIdentical() throws {
        let kept = [
            #" "future_number" : 12345678901234567890123456789012345678901234567890.10"#,
            #""future_object":{"a":[1,{"sun_requirement":"x,}"}],"b":"\"},{\\"}"#,
            #""instructions":"Sow \u00bd in, caf\#u{e9} 🌱""#,
        ]
        let json = "{" + kept[0] + "," + kept[1] + #","sun\u005frequirement":"shade","# + kept[2] + "}"
        var form = try Self.form(json)
        #expect(form.words[.sun] == "shade")   // an escaped key is still the same key
        form.words[.sun] = "full"
        #expect(try Self.saved(form, over: json) == "{" + kept.joined(separator: ",") + #","sun_requirement":"full"}"#)
    }

    @Test("stored text the app can't read in full is refused", arguments: [
        "", "{broken", "null", "[]", #"{"plant_spacing_inches":"18"}"#, #"{"plant_spacing_inches":18.5}"#,
        #"{"viability_years":1,"viability_years":2}"#,
    ])
    func malformedJSONIsRefused(_ json: String) {
        #expect(throws: GrowingDetailsSaveError.unreadable) { try GrowingInfoDocument(json) }
    }

    @Test("values the app doesn't know are kept until they are changed")
    func unfamiliarValuesAreKept() throws {
        let json = #"{"sun_requirement":"dappled","plant_spacing_inches":0,"soil_temp_min_f":-4}"#
        var form = try Self.form(json)
        #expect(form.unfamiliarWord(.sun) == "dappled")
        #expect(form.unfamiliarWord(.sowMethod) == nil)
        form.numbers[.rowSpacing] = "36"
        #expect(form.outcome() == .changes(["row_spacing_inches": .whole(36)]))
        #expect(form.unfamiliarWord(.sun) == "dappled")
        form.words[.sun] = "shade"
        #expect(form.unfamiliarWord(.sun) == "dappled")   // still offered, to go back to
        // Touching one end of a range checks the other end too.
        form.numbers[.soilTempMax] = "85"
        #expect(Self.invalidFields(form) == [.soilTempMin])
    }

    @Test("ranges may be one-sided but not reversed, whichever end changed")
    func rangeOrder() throws {
        var oneSided = try Self.form(nil)
        oneSided.numbers[.maturityMax] = "80"
        #expect(oneSided.outcome() == .changes(["days_to_maturity_max": .whole(80)]))

        let stored = #"{"days_to_maturity_min":60,"days_to_maturity_max":80}"#
        var raised = try Self.form(stored)
        raised.numbers[.maturityMin] = "81"
        #expect(Self.invalidFields(raised) == [.maturityMax])
        raised.numbers[.maturityMin] = "80"
        #expect(raised.outcome() == .changes(["days_to_maturity_min": .whole(80)]))

        // An already reversed range doesn't block other edits.
        var reversed = try Self.form(#"{"soil_temp_min_f":90,"soil_temp_max_f":60}"#)
        reversed.words[.sun] = "full"
        #expect(reversed.outcome() == .changes(["sun_requirement": .word("full")]))
    }

    @Test("text that isn't a plain number within the limits is refused", arguments: [
        (GrowingInfoSnapshot.NumberFact.seedDepth, ["abc", "-1", "24.01", "0,5", "1.2.3", ".", "1e1", "1/4", "½", "inf", "nan", "0x1"]),
        (.plantSpacing, ["0", "1201", "18.5", "18.", "1,200", "12 in", "99999999999999999999999"]),
        (.maturityMin, ["0", "3651"]),
        (.soilTempMax, ["31", "121"]),
    ])
    func invalidNumbers(_ fact: GrowingInfoSnapshot.NumberFact, _ texts: [String]) throws {
        for text in texts {
            var form = try Self.form(nil)
            form.numbers[fact] = text
            #expect(Self.invalidFields(form) == [fact], "\(text)")
        }
    }

    @Test("the limits themselves are accepted", arguments: GrowingInfoSnapshot.NumberFact.allCases)
    func limitsAreInclusive(_ fact: GrowingInfoSnapshot.NumberFact) throws {
        for limit in [fact.limits.lowerBound, fact.limits.upperBound] {
            var form = try Self.form(nil)
            form.numbers[fact] = String(limit)
            #expect(form.outcome() == .changes([fact.rawValue: fact.allowsDecimals ? .decimal(Double(limit)) : .whole(limit)]))
        }
    }

    @Test("numbers are shown and read with the user's decimal separator and digits")
    func localeNumbers() throws {
        let json = #"{"seed_depth_inches":0.25}"#
        var comma = try Self.form(json, locale: Self.german)
        #expect(comma.numbers[.seedDepth] == "0,25")
        #expect(comma.outcome() == .changes([:]))
        comma.numbers[.seedDepth] = "0,5"
        #expect(try Self.saved(comma, over: json) == #"{"seed_depth_inches":0.5}"#)
        comma.numbers[.seedDepth] = "1.5"   // a grouping mark here, so asked about rather than read as 15
        #expect(Self.invalidFields(comma) == [.seedDepth])

        var arabic = try Self.form(json, locale: Locale(identifier: "ar_EG"))
        #expect(arabic.outcome() == .changes([:]))
        arabic.numbers[.plantSpacing] = "١٨"
        #expect(arabic.outcome() == .changes(["plant_spacing_inches": .whole(18)]))
    }

    @Test("a precise depth is saved, reopened and shown with every digit", arguments: ["0.24", "0.125", "0.0625", "0.1234567"])
    func preciseDepths(_ text: String) throws {
        var form = try Self.form(#"{"seed_depth_inches":0.25}"#)
        form.numbers[.seedDepth] = text
        let json = try Self.saved(form, over: #"{"seed_depth_inches":0.25}"#)
        let reopened = try Self.form(json)
        #expect(reopened.stored.seed_depth_inches == Double(text))
        #expect(reopened.numbers[.seedDepth] == text)
        #expect(reopened.outcome() == .changes([:]))
    }

    @MainActor
    @Test("the seed screen shows a fraction only for exactly that depth", arguments: [
        (0.25, "1/4"), (0.5, "1/2"), (0.75, "3/4"), (1, "1"),
        (0.24, "0.24"), (0.26, "0.26"), (0.125, "0.125"), (0.98, "0.98"), (0, "0"), (2.5, "2.5"),
    ])
    func displayedDepths(_ depth: Double, _ shown: String) {
        #expect(SeedDetailView.formatInches(depth, locale: Self.us) == shown + "\"")
    }
}

@MainActor
@Suite("Saving growing details", .serialized)
struct GrowingDetailsSaveTests {
    private static let home = "hh-mine"
    private static let opened = WritableGarden(householdID: home, epoch: 1)
    private static let original = #"{"sun_requirement":"full","future_fact":[1.0],"instructions":"Pinch early"}"#
    private static let changes: GrowingInfoDocument.Changes = ["sun_requirement": .word("shade")]
    private static let clock: Int64 = 9_000_000_000_000

    @MainActor private final class Scope { var current: WritableGarden? = opened }

    /// One seed with a planting, and an engine whose fence reads `scope`.
    @MainActor
    private struct Rig {
        let container: ModelContainer
        let engine: SyncEngine
        let scope = Scope()

        init(container: ModelContainer = makeTestContainer(name: "growing-edit-\(UUID().uuidString)"), json: String? = original) throws {
            self.container = container
            engine = SyncEngine(container: container)
            let context = ModelContext(container)
            let seed = LocalSeed(
                id: "s", householdID: home, catalogID: "cat", state: .saved, packetCount: 3, locationID: "loc",
                yearPacked: 2025, source: .gift, customName: "Tomato", customVariety: "Synthetic", customCompany: "Co",
                customType: "Vegetable", notes: "Note", tagIDs: ["t"], createdAt: 1, updatedAt: clock)
            seed.growingInfoJSON = json
            context.insert(seed)
            context.insert(LocalPlantingEvent(
                id: "p", householdID: home, bedID: "b", seedID: "s", kindRaw: "sowing", plannedFor: "2027-04-20",
                xFeet: 1.5, yFeet: 2.5, createdAt: 1, updatedAt: 1))
            try context.save()
            let scope = scope
            engine.writeFence = GardenWriteFence(current: { scope.current })
        }

        func seed() throws -> LocalSeed { try #require(ModelContext(container).fetch(FetchDescriptor<LocalSeed>()).first) }

        /// Everything about the seed and its planting except the growing info and the clock.
        func rest() throws -> [String] {
            let seed = try seed()
            let event = try #require(ModelContext(container).fetch(FetchDescriptor<LocalPlantingEvent>()).first)
            var record = seed.cloudKitValue
            record.scalars["growingInfoJSON"] = nil
            record.scalars["updatedAt"] = nil
            return [seed.householdID, String(describing: record.scalars.sorted { $0.key < $1.key }),
                    String(describing: event.cloudKitValue.scalars.sorted { $0.key < $1.key }), "\(event.updatedAt)"]
        }

        func save(_ changes: GrowingInfoDocument.Changes = changes, garden: WritableGarden? = opened) throws {
            try engine.saveGrowingDetails(seedID: "s", openedIn: garden, originalJSON: original, changes: changes)
        }

        /// The save is refused with `error`, nothing is signalled and the seed is as it was.
        func expectRefused(_ error: GrowingDetailsSaveError, garden: WritableGarden? = opened, _ comment: Comment) throws {
            let before = try (seed().growingInfoJSON, seed().updatedAt, rest())
            var signals = 0
            engine.onLocalHouseholdMutation = { signals += 1 }
            #expect(throws: error, comment) { try save(garden: garden) }
            #expect(try (seed().growingInfoJSON, seed().updatedAt, rest()) == before, comment)
            #expect(signals == 0, comment)
        }

        func edit(_ change: (LocalSeed) -> Void) throws {
            let context = ModelContext(container)
            change(try #require(context.fetch(FetchDescriptor<LocalSeed>()).first))
            try context.save()
        }
    }

    @Test("a save changes only its facts, advances the clock and signals once")
    func saveChangesOnlyItsFacts() throws {
        let rig = try Rig()
        let rest = try rig.rest()
        var signals = 0
        rig.engine.onLocalHouseholdMutation = { signals += 1 }
        try rig.save()
        #expect(try rig.seed().growingInfoJSON
                == #"{"future_fact":[1.0],"instructions":"Pinch early","sun_requirement":"shade"}"#)
        #expect(try rig.seed().updatedAt == Self.clock + 1)
        #expect(try rig.rest() == rest)
        #expect(signals == 1)
        #expect(try ModelContext(rig.container).fetch(FetchDescriptor<LocalPendingWrite>()).isEmpty)
    }

    @Test("an unchanged Save writes nothing")
    func unchangedSaveWritesNothing() throws {
        let rig = try Rig()
        var signals = 0
        rig.engine.onLocalHouseholdMutation = { signals += 1 }
        let form = GrowingDetailsForm(stored: try GrowingInfoDocument(Self.original).snapshot)
        guard case .changes(let changes) = form.outcome() else { Issue.record("unchanged draft is invalid"); return }
        try rig.save(changes)
        #expect(try rig.seed().growingInfoJSON == Self.original)
        #expect(try rig.seed().updatedAt == Self.clock)
        #expect(signals == 0)
    }

    @Test("a blocked, switched or re-scoped garden refuses the save, and so does a retry")
    func changedGardenIsRefused() throws {
        let rig = try Rig()
        let scopes: [(WritableGarden?, Comment)] = [
            (nil, "blocked"), (WritableGarden(householdID: "hh-other", epoch: 1), "another garden"),
            (WritableGarden(householdID: Self.home, epoch: 2), "same garden, new epoch"),
        ]
        for (current, comment) in scopes {
            rig.scope.current = current
            try rig.expectRefused(.gardenChanged, comment)
            try rig.expectRefused(.gardenChanged, comment)
        }
        for householdID in [nil, ""] {
            let none = WritableGarden(householdID: householdID, epoch: 1)
            rig.scope.current = none
            try rig.expectRefused(.gardenChanged, garden: none, "opened with no garden")
        }
        rig.scope.current = Self.opened
        try rig.expectRefused(.gardenChanged, garden: nil, "opened while blocked")
    }

    @Test("a deleted, missing or foreign seed refuses the save")
    func unavailableSeedIsRefused() throws {
        let deleted = try Rig()
        try deleted.engine.enqueueDeleteSeed(id: "s")
        try deleted.expectRefused(.seedUnavailable, "deleted")

        let foreign = try Rig()
        try foreign.edit { $0.householdID = "hh-other" }
        try foreign.expectRefused(.seedUnavailable, "moved to another garden")

        #expect(throws: GrowingDetailsSaveError.seedUnavailable) {
            try foreign.engine.saveGrowingDetails(
                seedID: "missing", openedIn: Self.opened, originalJSON: nil, changes: Self.changes)
        }
    }

    @Test("a growing-info edit made meanwhile is never overwritten, but other edits don't block the save")
    func concurrentEditIsKept() throws {
        let rig = try Rig()
        try rig.engine.setLocalGrowingInfo(seedID: "s", snapshot: GrowingInfoSnapshot(sun_requirement: "partial"))
        try rig.expectRefused(.changedElsewhere, "changed")
        try rig.edit { $0.growingInfoJSON = nil }
        try rig.expectRefused(.changedElsewhere, "removed")

        let renamed = try Rig()
        try renamed.engine.enqueueUpdateSeed(id: "s", .init(notes: "Renamed meanwhile"))
        try renamed.save()
        #expect(try renamed.seed().notes == "Renamed meanwhile")
        #expect(try renamed.seed().growingInfo?.sun_requirement == "shade")
    }

    @Test("malformed stored data is never overwritten")
    func malformedDataIsKept() throws {
        let rig = try Rig(json: "{broken")
        #expect(throws: GrowingDetailsSaveError.unreadable) {
            try rig.engine.saveGrowingDetails(
                seedID: "s", openedIn: Self.opened, originalJSON: "{broken", changes: Self.changes)
        }
        #expect(try rig.seed().growingInfoJSON == "{broken")
        #expect(try rig.seed().updatedAt == Self.clock)
    }

    @Test("a saved correction is there after the store is reopened, and gives a planting window")
    func correctionSurvivesReopening() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("growing-edit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        func open() throws -> ModelContainer {
            let schema = Schema(SeedkeepSchema.all)
            return try ModelContainer(for: schema, configurations: ModelConfiguration(
                schema: schema, url: directory.appendingPathComponent("seedkeep.store"), cloudKitDatabase: .none))
        }
        let climate = HomeClimate(
            zip: "00000", latitude: 1, longitude: 1, usdaZone: "7a", avgLastFrost: "04-10", avgFirstFrost: "11-01")
        try autoreleasepool {
            let rig = try Rig(container: open())
            let before = try #require(try RecommendationStore.effectiveGrowingInfo(for: rig.seed()))
            #expect(!RecommendationStore.hasRuleInput(before))
            try rig.save([
                "frost_tolerance": .word("tender"), "sow_method": .word("direct"), "days_to_maturity_max": .whole(80),
            ])
        }
        let reopened = try open()
        let seed = try #require(ModelContext(reopened).fetch(FetchDescriptor<LocalSeed>()).first)
        let info = try #require(RecommendationStore.effectiveGrowingInfo(for: seed))
        #expect(info == GrowingInfoSnapshot(
            sun_requirement: "full", frost_tolerance: "tender", sow_method: "direct", days_to_maturity_max: 80,
            instructions: "Pinch early"))
        #expect(PlantingEngine.ruleBaseline(growingInfo: info, climate: climate, year: 2027)?.windowStart == "2027-04-10")
    }
}

/// What the editor opens with, through a real environment on fake CloudKit coordinators.
@MainActor
@Suite("Opening growing details", .serialized)
struct GrowingDetailsOpeningTests {
    private typealias Fence = GardenWriteFenceTests

    /// The seed as the seed screen holds it: from the main context, and updated in place by a sync.
    private static func shownSeed(_ env: AppEnvironment, householdID: String, json: String) throws -> LocalSeed {
        let context = env.container.mainContext
        let seed = LocalSeed(id: "s", householdID: householdID, state: .saved, packetCount: 1, source: .gift, createdAt: 1, updatedAt: 1)
        seed.growingInfoJSON = json
        context.insert(seed)
        try context.save()
        return seed
    }

    /// Changes the stored seed as a sync does: through its own context, not the seed screen's.
    private static func sync(_ env: AppEnvironment, _ change: (ModelContext, LocalSeed) -> Void) throws {
        let context = ModelContext(env.container)
        change(context, try #require(context.fetch(FetchDescriptor<LocalSeed>()).first))
        try context.save()
    }

    @Test("an update between showing and opening is what the draft starts from; a later one refuses the save")
    func interveningUpdates() async throws {
        let rig = try Fence.makeEnv("growingOpening")
        await rig.env.auth.restoreSession()
        let seed = try Self.shownSeed(rig.env, householdID: "hhr_g", json: #"{"seed_depth_inches":0.25}"#)
        let newer = #"{"seed_depth_inches":0.5,"sun_requirement":"shade"}"#
        seed.growingInfoJSON = newer
        try rig.env.container.mainContext.save()

        let opening = try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        #expect(opening.originalJSON == newer)
        #expect(opening.stored == GrowingInfoSnapshot(sun_requirement: "shade", seed_depth_inches: 0.5))

        let newest = #"{"seed_depth_inches":0.75}"#
        seed.growingInfoJSON = newest
        try rig.env.container.mainContext.save()
        #expect(opening.originalJSON == newer)   // the open draft keeps the token it was made from
        #expect(throws: GrowingDetailsSaveError.changedElsewhere) {
            try opening.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        }
        #expect(try ModelContext(rig.env.container).fetch(FetchDescriptor<LocalSeed>()).first?.growingInfoJSON == newest)

        let reopened = try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        #expect(reopened.id != opening.id)
        #expect(reopened.stored.seed_depth_inches == 0.75)
        try reopened.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        #expect(try ModelContext(rig.env.container).fetch(FetchDescriptor<LocalSeed>()).first?.growingInfo?.seed_depth_inches == 1)
    }

    @Test("a deleted seed, or one outside the open garden, refuses to open the editor")
    func unavailableSeeds() async throws {
        let rig = try Fence.makeEnv("growingUnavailable")
        await rig.env.auth.restoreSession()
        let json = #"{"seed_depth_inches":0.25}"#
        let seed = try Self.shownSeed(rig.env, householdID: "hhr_g", json: json)
        #expect(try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env).garden?.householdID == "hhr_g")

        // The deletion syncs while the seed screen still shows the seed.
        seed.deletedAt = 2
        try rig.env.container.mainContext.save()
        #expect(throws: GrowingDetailsSaveError.seedUnavailable) {
            try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        }

        seed.deletedAt = nil
        seed.householdID = "hhr_other"
        try rig.env.container.mainContext.save()
        #expect(throws: GrowingDetailsSaveError.seedUnavailable) {
            try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        }
        #expect(seed.growingInfoJSON == json)
    }

    @Test("a correction synced behind the shown seed is what opens, and a later one refuses the save")
    func correctionInAnotherContext() async throws {
        let rig = try Fence.makeEnv("growingSyncedCorrection")
        await rig.env.auth.restoreSession()
        let old = #"{"seed_depth_inches":0.25}"#
        let shown = try Self.shownSeed(rig.env, householdID: "hhr_g", json: old)
        let newer = #"{"seed_depth_inches":0.5,"sun_requirement":"shade"}"#
        try Self.sync(rig.env) { $1.growingInfoJSON = newer }
        #expect(shown.growingInfoJSON == old)   // the seed screen hasn't caught up

        let opening = try withExtendedLifetime(shown) { try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env) }
        #expect(opening.originalJSON == newer)
        #expect(opening.stored == GrowingInfoSnapshot(sun_requirement: "shade", seed_depth_inches: 0.5))

        let newest = #"{"seed_depth_inches":0.75}"#
        try Self.sync(rig.env) { $1.growingInfoJSON = newest }
        #expect(opening.originalJSON == newer)
        #expect(throws: GrowingDetailsSaveError.changedElsewhere) {
            try opening.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        }
        #expect(try ModelContext(rig.env.container).fetch(FetchDescriptor<LocalSeed>()).first?.growingInfoJSON == newest)
    }

    @Test("a seed deleted or moved behind the shown one refuses to open the editor")
    func deletionInAnotherContext() async throws {
        let changes: [(name: String, apply: (ModelContext, LocalSeed) -> Void)] = [
            ("tombstoned", { $1.deletedAt = 2 }),
            ("moved", { $1.householdID = "hhr_other" }),
            ("removed", { $0.delete($1) }),
        ]
        for (name, apply) in changes {
            let rig = try Fence.makeEnv("growingSynced-\(name)")
            await rig.env.auth.restoreSession()
            let shown = try Self.shownSeed(rig.env, householdID: "hhr_g", json: "{}")
            try Self.sync(rig.env, apply)
            #expect(shown.deletedAt == nil && shown.householdID == "hhr_g", "\(name): the seed screen hasn't caught up")
            #expect(throws: GrowingDetailsSaveError.seedUnavailable, "\(name)") {
                try withExtendedLifetime(shown) { try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env) }
            }
        }
    }

    @Test("no writable garden refuses to open the editor, whether signed out or gone")
    func noWritableGarden() async throws {
        let signedOut = try Fence.makeEnv("growingSignedOut")
        #expect(signedOut.env.writableGarden != nil && signedOut.env.writableGarden?.householdID == nil)
        let gone = try Fence.makeEnv("growingGone", prepare: { try Fence.markGone($0, Fence.keyA, "hhr_g") })
        await gone.env.auth.restoreSession()
        #expect(gone.env.writableGarden == nil)
        for env in [signedOut.env, gone.env] {
            _ = try Self.shownSeed(env, householdID: "hhr_g", json: "{}")
            #expect(throws: GrowingDetailsSaveError.gardenChanged) {
                try GrowingDetailsEditor.Opening(seedID: "s", in: env)
            }
        }
    }

    @Test("a paused iCloud account still allows local edits to the owner's garden")
    func pausedOwner() async throws {
        let rig = try Fence.makeEnv("growingPausedOwner")
        await rig.env.auth.restoreSession()
        _ = try Self.shownSeed(rig.env, householdID: "hhr_g", json: "{}")
        rig.env.auth.pauseForAccountChange()
        #expect(rig.env.cloudKit == nil)
        let draft = try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        try draft.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        #expect(try ModelContext(rig.env.container).fetch(FetchDescriptor<LocalSeed>()).first?.growingInfo?.seed_depth_inches == 1)
    }

    @Test("a view-only garden refuses to open the editor, and refuses a draft opened before it became view only")
    func viewOnlyGarden() async throws {
        let shared = "hh-shared-\(UUID().uuidString)"
        let rig = try Fence.makeEnv("growingViewOnly")
        let provisioner = FakeGardenProvisioner()
        provisioner.setExistingRoot(householdID: shared)
        rig.coordinators.provisioner = provisioner
        ActiveGardenContext.recordParticipant(
            zoneName: SeedkeepRecordNames.zoneName(householdID: shared), ownerName: "_owner", in: rig.defaults)
        defer {
            for key in UserDefaults.standard.dictionaryRepresentation().keys
            where key.hasPrefix(HouseholdCloudCoordinator.migratedKeyPrefix) && key.hasSuffix(shared) {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        await rig.env.auth.restoreSession()
        let json = #"{"seed_depth_inches":0.25}"#
        _ = try Self.shownSeed(rig.env, householdID: shared, json: json)
        func stored() throws -> String? {
            try ModelContext(rig.env.container).fetch(FetchDescriptor<LocalSeed>()).first?.growingInfoJSON
        }
        await rig.env.syncIfPossible()
        #expect(rig.env.cloudKit?.isViewOnly == false)
        let opening = try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)

        provisioner.permission = .readOnly
        await rig.env.syncIfPossible()
        let denied = GrowingDetailsEditor.ViewOnly(notice: AppEnvironment.viewOnlyNotice)
        #expect(rig.env.cloudKit?.isViewOnly == true)
        #expect(rig.env.writableGarden == opening.garden)   // the write fence alone would allow it
        #expect(throws: denied) {
            try opening.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        }
        #expect(throws: denied) {
            try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        }
        #expect(denied.localizedDescription == AppEnvironment.viewOnlyNotice)   // the seed screen's banner
        #expect(try stored() == json)

        // The same draft saves once the permission comes back.
        provisioner.permission = .readWrite
        await rig.env.syncIfPossible()
        try opening.save(["seed_depth_inches": .decimal(1)], in: rig.env)
        #expect(try stored() == #"{"seed_depth_inches":1}"#)

        // A pause hides the coordinator, but the participant's local garden is still present.
        let draft = try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        provisioner.permission = .readOnly
        await rig.env.syncIfPossible()
        #expect(rig.env.cloudKit?.isViewOnly == true)
        rig.env.auth.pauseForAccountChange()
        #expect(rig.env.cloudKit == nil)
        #expect(rig.env.writableGarden?.householdID == shared)
        #expect(throws: GrowingDetailsEditor.ViewOnly.self) {
            try GrowingDetailsEditor.Opening(seedID: "s", in: rig.env)
        }
        #expect(throws: GrowingDetailsEditor.ViewOnly.self) {
            try draft.save(["seed_depth_inches": .decimal(2)], in: rig.env)
        }
        #expect(try stored() == #"{"seed_depth_inches":1}"#)
    }
}
