import Foundation
import SwiftData
import SeedkeepKit

/// SwiftData mirror of `SeedDTO`. Stores `state` and `source` as the raw
/// strings of `SeedState` / `SeedSource` so the schema doesn't depend on
/// Swift enum metadata. Convenience accessors translate.
@Model
public final class LocalSeed {
    @Attribute(.unique) public var id: String
    public var householdID: String
    public var catalogID: String?
    public var stateRaw: String
    public var packetCount: Int
    public var locationID: String?
    public var yearPacked: Int?
    public var sourceRaw: String
    public var customName: String?
    public var customVariety: String?
    public var customCompany: String?
    /// User-assigned high-level category (e.g. "Pepper", "Tomato", "Herb")
    /// used to group/filter the Library. Defaults to the extraction or
    /// catalog `common_name` at save time and syncs through the CloudKit
    /// household record.
    public var customType: String?
    public var notes: String?
    /// Tag IDs as a JSON-encoded array. SwiftData supports `[String]` natively
    /// but JSON keeps the schema flat for cross-version migrations.
    public var tagIDsJSON: String
    /// Snapshot of horticultural fields captured at save time (from a catalog
    /// match or AI extraction). The catalog remains the source of truth, while
    /// this household snapshot syncs through CloudKit so the user can see depth,
    /// temperature, and spacing offline or before the catalog row is populated.
    public var growingInfoJSON: String?
    public var createdAt: Int64
    public var updatedAt: Int64
    public var deletedAt: Int64?

    public init(
        id: String,
        householdID: String,
        catalogID: String? = nil,
        state: SeedState,
        packetCount: Int,
        locationID: String? = nil,
        yearPacked: Int? = nil,
        source: SeedSource,
        customName: String? = nil,
        customVariety: String? = nil,
        customCompany: String? = nil,
        customType: String? = nil,
        notes: String? = nil,
        tagIDs: [String] = [],
        growingInfo: GrowingInfoSnapshot? = nil,
        createdAt: Int64,
        updatedAt: Int64,
        deletedAt: Int64? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.catalogID = catalogID
        self.stateRaw = state.rawValue
        self.packetCount = packetCount
        self.locationID = locationID
        self.yearPacked = yearPacked
        self.sourceRaw = source.rawValue
        self.customName = customName
        self.customVariety = customVariety
        self.customCompany = customCompany
        self.customType = customType
        self.notes = notes
        self.tagIDsJSON = (try? String(data: JSONEncoder().encode(tagIDs), encoding: .utf8)) ?? "[]"
        self.growingInfoJSON = growingInfo.flatMap { snap in
            (try? JSONEncoder().encode(snap)).flatMap { String(data: $0, encoding: .utf8) }
        }
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    public var state: SeedState {
        get { SeedState(rawValue: stateRaw) ?? .active }
        set { stateRaw = newValue.rawValue }
    }

    public var source: SeedSource {
        get { SeedSource(rawValue: sourceRaw) ?? .store }
        set { sourceRaw = newValue.rawValue }
    }

    public var tagIDs: [String] {
        get {
            guard let data = tagIDsJSON.data(using: .utf8) else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            tagIDsJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]"
        }
    }

    public var growingInfo: GrowingInfoSnapshot? {
        get {
            guard let json = growingInfoJSON,
                  let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(GrowingInfoSnapshot.self, from: data)
        }
        set {
            growingInfoJSON = newValue.flatMap { snap in
                (try? JSONEncoder().encode(snap)).flatMap { String(data: $0, encoding: .utf8) }
            }
        }
    }

    /// Display name preferring the user-set custom name, falling back to
    /// the catalog (resolved by the view layer when needed).
    public var displayName: String {
        customName?.trimmedNonEmpty ?? "Untitled seed"
    }

    /// `true` when the packet is at least 3 calendar years old. UI uses
    /// this to render the "older — check germination" badge per the
    /// generic-3-year-threshold decision in `decisions.md`.
    public func isOlderThanThresholdYears(_ threshold: Int = 3, currentYear: Int) -> Bool {
        guard let year = yearPacked else { return false }
        return (currentYear - year) >= threshold
    }
}

// trimmedNonEmpty lives in AddSeedView.swift as an internal-access
// String extension; reuse it here.

/// Local snapshot of horticultural facts surfaced to the user in the seed
/// detail view. Captured at save time from a catalog match or AI extraction
/// so the user always sees the values they reviewed — even offline, for
/// manual entries, or when the catalog row hasn't yet been populated.
///
/// Field names mirror `CatalogSeedDTO` / `ExtractionFields` so existing
/// formatting helpers (`humanFrost`, `formatRange`, …) can be reused as-is.
public struct GrowingInfoSnapshot: Codable, Sendable, Equatable {
    public var scientific_name: String?
    public var life_cycle: String?
    public var sun_requirement: String?
    public var frost_tolerance: String?
    public var sow_method: String?
    public var seed_depth_inches: Double?
    public var days_to_germinate_min: Int?
    public var days_to_germinate_max: Int?
    public var days_to_maturity_min: Int?
    public var days_to_maturity_max: Int?
    public var soil_temp_min_f: Int?
    public var soil_temp_max_f: Int?
    public var plant_spacing_inches: Int?
    public var row_spacing_inches: Int?
    public var hardiness_zone_min: Int?
    public var hardiness_zone_max: Int?
    public var viability_years: Int?
    public var instructions: String?

    public init(
        scientific_name: String? = nil,
        life_cycle: String? = nil,
        sun_requirement: String? = nil,
        frost_tolerance: String? = nil,
        sow_method: String? = nil,
        seed_depth_inches: Double? = nil,
        days_to_germinate_min: Int? = nil,
        days_to_germinate_max: Int? = nil,
        days_to_maturity_min: Int? = nil,
        days_to_maturity_max: Int? = nil,
        soil_temp_min_f: Int? = nil,
        soil_temp_max_f: Int? = nil,
        plant_spacing_inches: Int? = nil,
        row_spacing_inches: Int? = nil,
        hardiness_zone_min: Int? = nil,
        hardiness_zone_max: Int? = nil,
        viability_years: Int? = nil,
        instructions: String? = nil
    ) {
        self.scientific_name = scientific_name
        self.life_cycle = life_cycle
        self.sun_requirement = sun_requirement
        self.frost_tolerance = frost_tolerance
        self.sow_method = sow_method
        self.seed_depth_inches = seed_depth_inches
        self.days_to_germinate_min = days_to_germinate_min
        self.days_to_germinate_max = days_to_germinate_max
        self.days_to_maturity_min = days_to_maturity_min
        self.days_to_maturity_max = days_to_maturity_max
        self.soil_temp_min_f = soil_temp_min_f
        self.soil_temp_max_f = soil_temp_max_f
        self.plant_spacing_inches = plant_spacing_inches
        self.row_spacing_inches = row_spacing_inches
        self.hardiness_zone_min = hardiness_zone_min
        self.hardiness_zone_max = hardiness_zone_max
        self.viability_years = viability_years
        self.instructions = instructions
    }

    public var hasAny: Bool {
        scientific_name != nil
            || life_cycle != nil
            || sun_requirement != nil
            || frost_tolerance != nil
            || sow_method != nil
            || seed_depth_inches != nil
            || days_to_germinate_min != nil || days_to_germinate_max != nil
            || days_to_maturity_min != nil || days_to_maturity_max != nil
            || soil_temp_min_f != nil || soil_temp_max_f != nil
            || plant_spacing_inches != nil
            || row_spacing_inches != nil
            || hardiness_zone_min != nil || hardiness_zone_max != nil
            || viability_years != nil
            || (instructions?.isEmpty == false)
    }

    /// Applies a server-side catalog correction (`applied_patch`) to
    /// this snapshot. Values arrive as strings (the audit log's
    /// `new_value` text); numeric fields are parsed. Returns `false`
    /// when the field isn't carried by the snapshot or the value
    /// doesn't parse — callers leave the snapshot untouched then.
    public mutating func applyCorrection(fieldName: String, rawValue: String) -> Bool {
        switch fieldName {
        case "scientific_name": scientific_name = rawValue
        case "life_cycle": life_cycle = rawValue
        case "sun_requirement": sun_requirement = rawValue
        case "frost_tolerance": frost_tolerance = rawValue
        case "sow_method": sow_method = rawValue
        case "instructions": instructions = rawValue
        case "seed_depth_inches":
            guard let v = Double(rawValue) else { return false }
            seed_depth_inches = v
        case "days_to_germinate_min":
            guard let v = Int(rawValue) else { return false }
            days_to_germinate_min = v
        case "days_to_germinate_max":
            guard let v = Int(rawValue) else { return false }
            days_to_germinate_max = v
        case "days_to_maturity_min":
            guard let v = Int(rawValue) else { return false }
            days_to_maturity_min = v
        case "days_to_maturity_max":
            guard let v = Int(rawValue) else { return false }
            days_to_maturity_max = v
        case "soil_temp_min_f":
            guard let v = Int(rawValue) else { return false }
            soil_temp_min_f = v
        case "soil_temp_max_f":
            guard let v = Int(rawValue) else { return false }
            soil_temp_max_f = v
        case "plant_spacing_inches":
            guard let v = Int(rawValue) else { return false }
            plant_spacing_inches = v
        case "row_spacing_inches":
            guard let v = Int(rawValue) else { return false }
            row_spacing_inches = v
        case "hardiness_zone_min":
            guard let v = Int(rawValue) else { return false }
            hardiness_zone_min = v
        case "hardiness_zone_max":
            guard let v = Int(rawValue) else { return false }
            hardiness_zone_max = v
        case "viability_years":
            guard let v = Int(rawValue) else { return false }
            viability_years = v
        default:
            return false
        }
        return true
    }
}

/// The ten growing details supported by the editor and their stored values.
extension GrowingInfoSnapshot {
    enum WordFact: String, CaseIterable, Sendable {
        case sun = "sun_requirement"
        case frostTolerance = "frost_tolerance"
        case sowMethod = "sow_method"

        var allowed: [String] {
            switch self {
            case .sun: ["full", "partial", "shade"]
            case .frostTolerance: ["tender", "half_hardy", "hardy"]
            case .sowMethod: ["direct", "transplant", "either"]
            }
        }
    }

    enum NumberFact: String, CaseIterable, Sendable {
        case seedDepth = "seed_depth_inches"
        case plantSpacing = "plant_spacing_inches"
        case rowSpacing = "row_spacing_inches"
        case maturityMin = "days_to_maturity_min"
        case maturityMax = "days_to_maturity_max"
        case soilTempMin = "soil_temp_min_f"
        case soilTempMax = "soil_temp_max_f"

        var limits: ClosedRange<Int> {
            switch self {
            case .seedDepth: 0...24
            case .plantSpacing, .rowSpacing: 1...1200
            case .maturityMin, .maturityMax: 1...3650
            case .soilTempMin, .soilTempMax: 32...120
            }
        }

        /// Only the depth is stored as a decimal; the rest are whole numbers.
        var allowsDecimals: Bool { self == .seedDepth }
    }

    func word(_ fact: WordFact) -> String? {
        switch fact {
        case .sun: sun_requirement
        case .frostTolerance: frost_tolerance
        case .sowMethod: sow_method
        }
    }

    func number(_ fact: NumberFact) -> Double? {
        switch fact {
        case .seedDepth: seed_depth_inches
        case .plantSpacing: plant_spacing_inches.map(Double.init)
        case .rowSpacing: row_spacing_inches.map(Double.init)
        case .maturityMin: days_to_maturity_min.map(Double.init)
        case .maturityMax: days_to_maturity_max.map(Double.init)
        case .soilTempMin: soil_temp_min_f.map(Double.init)
        case .soilTempMax: soil_temp_max_f.map(Double.init)
        }
    }
}
