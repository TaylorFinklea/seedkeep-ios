// Lenient cell readers for the Seeds CSV import (Track B). A gardener's sheet writes counts and years
// the way people do ("2 pkts", "2023-24", "3/15/2023"). Each reader accepts a few explicit forms and
// nothing else: a cell that is not clearly one number is nil, and the caller reports it as a row error.
// Never a guess. Pure, like the rest of the import.
import Foundation
import SeedkeepKit

extension SeedCSVImport {
    /// Unit words a packet count may carry, compared lowercased.
    private static let packetUnits: Set<String> = ["pkt", "pkts", "packet", "packets", "pack", "packs"]

    /// A packet count. After trimming, the whole cell must be: an optional `x` or `×`, optional spaces,
    /// one run of ASCII digits, optional spaces, an optional unit word (`pkt`, `pkts`, `packet`,
    /// `packets`, `pack`, `packs`, any ASCII case), and a final `.` only after that word ("1 pkt.").
    /// Anything else, including a sign, a decimal point ("3.") or any other word, is nil.
    static func lenientCount(_ raw: String) -> Int? {
        var rest = Substring(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        if rest.first == "x" || rest.first == "×" { rest = rest.dropFirst() }
        rest = rest.drop { $0 == " " }
        let digits = rest.prefix { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty, let count = Int(digits) else { return nil }
        rest = rest.dropFirst(digits.count).drop { $0 == " " }
        if rest.isEmpty { return count }
        if rest.last == "." { rest = rest.dropLast() }
        // ASCII only, so a look-alike such as the Kelvin sign (which lowercases to "k") is not a unit.
        guard rest.allSatisfy(\.isASCII), packetUnits.contains(rest.lowercased()) else { return nil }
        return count
    }

    /// A year. After trimming, every character must be an ASCII digit, a space, `/`, `-` or `.`, and the
    /// first must be a digit. Exactly one run of digits is four long and within 1900...2100; every other
    /// run is one or two digits, as in a month, day or "-24" (so "2024 12345" is not a year). Anything
    /// else is nil.
    static func lenientYear(_ raw: String) -> Int? {
        let cell = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        func isDigit(_ character: Character) -> Bool { character.isASCII && character.isNumber }
        guard let first = cell.first, isDigit(first),
              cell.allSatisfy({ isDigit($0) || " /-.".contains($0) }) else { return nil }
        let runs = cell.split { !isDigit($0) }
        let fourDigitRuns = runs.filter { $0.count == 4 }
        guard runs.allSatisfy({ $0.count <= 2 || $0.count == 4 }),
              fourDigitRuns.count == 1, let year = Int(String(fourDigitRuns[0])), (1900...2100).contains(year) else {
            return nil
        }
        return year
    }

    /// Other words sheets use for each status, in `headerKey` form. "gone" is deliberately absent, and so
    /// is a bare "used", which can mean an opened packet as well as one used up.
    static let statusWords: [String: SeedState] = {
        let table: [SeedState: [String]] = [
            .active: ["have", "in stock", "stock", "yes", "y", "owned"],
            .wishlist: ["wish list", "wish", "want", "wanted", "to buy", "buy", "need"],
            .saved: ["saved seed", "home saved", "self saved"],
            .archived: ["archive", "used up", "out", "out of stock", "empty", "finished"],
        ]
        var words: [String: SeedState] = [:]
        for (state, keys) in table {
            for key in keys {
                precondition(words.updateValue(state, forKey: key) == nil, "status word \(key) is listed twice")
            }
        }
        return words
    }()

    /// A status: Seedkeep's own word in any case, else a word from `statusWords` compared in `headerKey`
    /// form ("Wish List", "Home-saved", "used_up"), else nil. The cell may hold only ASCII letters, spaces,
    /// hyphens and underscores, so a question ("Out of stock?"), a mark ("~out") or a look-alike
    /// character is not a status.
    static func lenientStatus(_ raw: String) -> SeedState? {
        let cell = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cell.allSatisfy({ $0.isASCII && ($0.isLetter || " -_".contains($0)) }) else { return nil }
        return SeedState(rawValue: cell.lowercased()) ?? statusWords[headerKey(cell)]
    }
}
