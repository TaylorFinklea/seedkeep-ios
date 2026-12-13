// One Seeds-table row (redesign R1). The SHAPE is a parent-owned contract; slice B owns the
// mapping (`rows(...)`) and may extend it, but keeps these fields and their meaning.
import Foundation

/// A value snapshot of a seed for display, sorting, filtering, search, CSV and the palette.
/// Built from SwiftData rows; never edited directly (edits go through `SyncEngine`).
struct SeedTableRow: Identifiable, Hashable, Sendable {
    let id: String
    /// What the Library shows today (`LocalSeed.displayName`).
    var name: String
    var variety: String
    var type: String
    var company: String
    var year: Int?
    var packets: Int
    /// `SeedState` raw value: active, wishlist, saved, archived.
    var state: String
    var locationID: String?
    var locationName: String
    var tagIDs: [String]
    var tagNames: [String]
    var notes: String
    /// `PlantingRecommendation.verdict` raw value, or nil when there is no recommendation.
    var verdict: String?
    /// Human verdict label as the app already words it, or "" when none.
    var verdictLabel: String
    var catalogID: String?
    var updatedAt: Int64
}

extension SeedTableRow {
    /// Maps live models to rows. SLICE B owns this body (replace the placeholder); the shell
    /// (slice A) calls it once per data change to feed the table, sidebar count and palette.
    /// `recommendations` is keyed by seed id: compute them once, never per row.
    ///
    /// Deleted seeds, locations and tags are skipped. Tag ids that no longer resolve keep their
    /// place in `tagIDs` (writes must not drop them) but are left out of `tagNames`.
    @MainActor
    static func rows(
        seeds: [LocalSeed],
        locations: [LocalLocation],
        tags: [LocalTag],
        recommendations: [String: PlantingRecommendation]
    ) -> [SeedTableRow] {
        var locationNames: [String: String] = [:]
        for location in locations where location.deletedAt == nil {
            locationNames[location.id] = location.name
        }
        var tagNames: [String: String] = [:]
        for tag in tags where tag.deletedAt == nil {
            tagNames[tag.id] = tag.name
        }

        // `LocalSeed.tagIDs` decodes JSON with a new decoder on every read. Seeds mostly share a
        // few tag lists, so decode each distinct list once, with one decoder.
        let decoder = JSONDecoder()
        var decodedTagIDs: [String: [String]] = [:]

        var rows: [SeedTableRow] = []
        rows.reserveCapacity(seeds.count)
        for seed in seeds where seed.deletedAt == nil {
            let verdict = recommendations[seed.id]?.verdict
            let verdictText: String
            if let verdict {
                verdictText = Self.verdictLabel(for: verdict)
            } else {
                verdictText = ""
            }
            let tagIDsJSON = seed.tagIDsJSON
            let tagIDs: [String]
            if let cached = decodedTagIDs[tagIDsJSON] {
                tagIDs = cached
            } else {
                tagIDs = Self.decodeTagIDs(tagIDsJSON, using: decoder)
                decodedTagIDs[tagIDsJSON] = tagIDs
            }
            rows.append(SeedTableRow(
                id: seed.id,
                name: seed.displayName,
                variety: seed.customVariety?.trimmedNonEmpty ?? "",
                type: seed.customType?.trimmedNonEmpty ?? "",
                company: seed.customCompany?.trimmedNonEmpty ?? "",
                year: seed.yearPacked,
                packets: seed.packetCount,
                state: seed.stateRaw,
                locationID: seed.locationID,
                locationName: seed.locationID.flatMap { locationNames[$0] } ?? "",
                tagIDs: tagIDs,
                tagNames: tagIDs.compactMap { tagNames[$0] },
                notes: seed.notes ?? "",
                verdict: verdict,
                verdictLabel: verdictText,
                catalogID: seed.catalogID,
                updatedAt: seed.updatedAt
            ))
        }
        return rows
    }

    /// The same decoding as `LocalSeed.tagIDs`: unreadable JSON is no tags.
    static func decodeTagIDs(_ json: String, using decoder: JSONDecoder) -> [String] {
        guard let data = json.data(using: .utf8) else { return [] }
        return (try? decoder.decode([String].self, from: data)) ?? []
    }

    /// The verdict wording the app already uses (`RecommendationPanel`'s `VerdictInfo`), so the
    /// Library and the Workbench agree during the transition.
    static func verdictLabel(for raw: String) -> String {
        switch raw {
        case "plant_now": return "Plant now"
        case "plant_soon": return "Plant soon"
        case "too_early": return "Too early"
        case "late": return "Window closing"
        case "too_late": return "Missed this year"
        // "unknown" is final on the device (N2): there is no window to wait for.
        default: return "No window"
        }
    }

    /// Tag names joined the way the Tags column and the CSV show them.
    var tagsText: String {
        tagNames.joined(separator: "; ")
    }

    /// `year` as a non-optional sort key (Optional is not Comparable, which `TableColumn` needs).
    /// Blank years still sort last: the sort checks `year` itself for blankness.
    var yearSortKey: Int {
        year ?? 0
    }
}
