import Foundation

/// A seed's stored growing-info JSON, split into its top-level members so that an edit replaces only
/// the facts it changes. Every other member, including ones this version doesn't know, keeps its
/// exact text. (Decoding and re-encoding would drop unknown keys and could round their numbers.)
struct GrowingInfoDocument {
    enum Value: Equatable, Sendable {
        case word(String), whole(Int), decimal(Double)
    }

    /// New values by stored key; `.some(nil)` removes the fact.
    typealias Changes = [String: Value?]

    let snapshot: GrowingInfoSnapshot
    private let members: [(key: String, text: String)]

    /// nil is a seed with no growing info yet. Throws `.unreadable` for anything the app can't read
    /// in full, so it is never overwritten.
    init(_ json: String?) throws {
        guard let json else {
            (snapshot, members) = (GrowingInfoSnapshot(), [])
            return
        }
        do {
            snapshot = try JSONDecoder().decode(GrowingInfoSnapshot.self, from: Data(json.utf8))
            members = try Self.split(json)
        } catch {
            throw GrowingDetailsSaveError.unreadable
        }
        guard Set(members.map(\.key)).count == members.count else { throw GrowingDetailsSaveError.unreadable }
    }

    /// The JSON with `changes` made. It stays an object ("{}") when the last fact is removed.
    func applying(_ changes: Changes) throws -> String {
        var result = members.filter { !changes.keys.contains($0.key) }.map(\.text)
        for (key, value) in changes.sorted(by: { $0.key < $1.key }) {
            guard let value else { continue }
            result.append("\(try Self.encode(key)):\(try Self.encode(value))")
        }
        return "{\(result.joined(separator: ","))}"
    }

    private static func encode(_ value: Value) throws -> String {
        switch value {
        case .word(let word): try encode(word)
        case .whole(let number): try encode(number)
        case .decimal(let number): try encode(number)
        }
    }

    private static func encode(_ value: some Encodable) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }

    /// The members of a JSON object that has already been decoded, so only strings and nesting need
    /// tracking. Works on bytes: every delimiter is ASCII.
    private static func split(_ json: String) throws -> [(key: String, text: String)] {
        let bytes = Array(json.utf8)
        var members: [(key: String, text: String)] = []
        var (depth, start) = (0, 0)
        var keyEnd: Int?
        var (inString, escaped) = (false, false)

        func finish(at end: Int) throws {
            guard let colon = keyEnd else { return }   // an empty object
            let key = try JSONDecoder().decode(String.self, from: Data(bytes[start..<colon]))
            members.append((key, String(decoding: bytes[start..<end], as: UTF8.self)))
            keyEnd = nil
        }

        for (index, byte) in bytes.enumerated() {
            if inString {
                if escaped { escaped = false }
                else if byte == UInt8(ascii: "\\") { escaped = true }
                else if byte == UInt8(ascii: "\"") { inString = false }
                continue
            }
            switch byte {
            case UInt8(ascii: "\""):
                inString = true
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                depth += 1
                if depth == 1 { start = index + 1 }
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if depth == 1 { try finish(at: index) }
                depth -= 1
            case UInt8(ascii: ":") where depth == 1:
                keyEnd = index
            case UInt8(ascii: ",") where depth == 1:
                try finish(at: index)
                start = index + 1
            default:
                break
            }
        }
        return members
    }
}

/// Why a growing-details draft can never be saved: what it was opened with is no longer there. The
/// editor keeps the draft on screen, but it has to be reopened. Any other error can be retried.
enum GrowingDetailsSaveError: LocalizedError, Equatable {
    case gardenChanged, seedUnavailable, changedElsewhere, unreadable

    var message: String {
        switch self {
        case .gardenChanged:
            "Your garden or iCloud connection changed, so these edits can't be saved. Note what you need, then cancel and open the editor again."
        case .seedUnavailable:
            "This seed was deleted or is no longer in this garden, so these edits can't be saved."
        case .changedElsewhere:
            "This seed's growing details changed after you opened the editor, so these edits can't be saved. Note what you need, then cancel and open the editor again."
        case .unreadable:
            "This seed's stored growing details can't be read, so they can't be edited here."
        }
    }

    var errorDescription: String? { message }
}
