import Foundation

/// The "Edit growing details" draft: the ten facts garden planning uses, as typed. Nothing is stored
/// until Save. A fact the user didn't touch is never sent, whatever is stored for it.
struct GrowingDetailsForm: Equatable {
    typealias WordFact = GrowingInfoSnapshot.WordFact
    typealias NumberFact = GrowingInfoSnapshot.NumberFact

    enum Outcome: Equatable {
        case changes(GrowingInfoDocument.Changes)
        /// A message for each field that needs fixing.
        case invalid([NumberFact: String])
    }

    /// The facts that are the two ends of a range, checked together.
    private static let ranges: [(min: NumberFact, max: NumberFact)] = [
        (.maturityMin, .maturityMax), (.soilTempMin, .soilTempMax),
    ]

    let stored: GrowingInfoSnapshot
    /// Numbers are shown and read in this locale.
    let locale: Locale
    /// The stored value or a choice; nil is unknown.
    var words: [WordFact: String]
    /// Text as typed; blank is unknown.
    var numbers: [NumberFact: String]
    private let storedNumbers: [NumberFact: String]

    init(stored: GrowingInfoSnapshot, locale: Locale = .current) {
        self.stored = stored
        self.locale = locale
        words = Dictionary(uniqueKeysWithValues: WordFact.allCases.compactMap { fact in
            stored.word(fact).map { (fact, $0) }
        })
        storedNumbers = Dictionary(uniqueKeysWithValues: NumberFact.allCases.compactMap { fact in
            stored.number(fact).map { (fact, Self.format($0, locale)) }
        })
        numbers = storedNumbers
    }

    /// The stored word when the app doesn't know it, so the picker can offer to keep it.
    func unfamiliarWord(_ fact: WordFact) -> String? {
        stored.word(fact).flatMap { fact.allowed.contains($0) ? nil : $0 }
    }

    /// What Save would write, or what has to be fixed first.
    func outcome() -> Outcome {
        var changes: GrowingInfoDocument.Changes = [:]
        var errors: [NumberFact: String] = [:]

        for fact in WordFact.allCases where words[fact] != stored.word(fact) {
            changes.updateValue(words[fact].map { .word($0) }, forKey: fact.rawValue)
        }

        var values: [NumberFact: Double] = [:]
        for fact in NumberFact.allCases {
            let text = trimmed(fact)
            if text == storedNumbers[fact] ?? "" {
                values[fact] = stored.number(fact)
            } else if text.isEmpty {
                changes.updateValue(nil, forKey: fact.rawValue)
            } else if let value = Self.parse(text, fact, locale) {
                values[fact] = value
                if value != stored.number(fact) {
                    changes[fact.rawValue] = fact.allowsDecimals ? .decimal(value) : .whole(Int(value))
                }
            } else {
                errors[fact] = Self.message(fact, locale)
            }
        }

        // Changing one end of a range checks both, including an end that was left alone.
        for range in Self.ranges where [range.min, range.max].contains(where: { changes.keys.contains($0.rawValue) }) {
            for fact in [range.min, range.max] {
                if let value = values[fact], !Self.accepts(value, fact) { errors[fact] = Self.message(fact, locale) }
            }
            if errors[range.min] == nil, errors[range.max] == nil,
               let low = values[range.min], let high = values[range.max], low > high {
                errors[range.max] = "This can't be less than the number above it."
            }
        }
        return errors.isEmpty ? .changes(changes) : .invalid(errors)
    }

    private func trimmed(_ fact: NumberFact) -> String {
        (numbers[fact] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func accepts(_ value: Double, _ fact: NumberFact) -> Bool {
        value >= Double(fact.limits.lowerBound) && value <= Double(fact.limits.upperBound)
    }

    /// Every digit of the stored number, so a precise depth reads back as it was entered.
    static func format(_ value: Double, _ locale: Locale) -> String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...17)).locale(locale))
    }

    /// Digits with at most one of the locale's decimal separators, within the fact's limits. Stricter
    /// than the system parser, which can take the other separator for grouping and read "0,5" as 5.
    private static func parse(_ text: String, _ fact: NumberFact, _ locale: Locale) -> Double? {
        let parts = text.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count == 1 || (parts.count == 2 && fact.allowsDecimals) else { return nil }
        var plain: [String] = []
        for part in parts {
            var digits = ""
            for scalar in part.unicodeScalars {
                guard scalar.properties.numericType == .decimal, let digit = scalar.properties.numericValue else {
                    return nil
                }
                digits += String(Int(digit))
            }
            plain.append(digits)
        }
        guard plain.contains(where: { !$0.isEmpty }) else { return nil }
        guard let value = Double(plain.map { $0.isEmpty ? "0" : $0 }.joined(separator: ".")),
              accepts(value, fact) else { return nil }
        return value
    }

    private static func message(_ fact: NumberFact, _ locale: Locale) -> String {
        let (low, high) = (format(Double(fact.limits.lowerBound), locale), format(Double(fact.limits.upperBound), locale))
        return fact.allowsDecimals
            ? "Enter a number from \(low) to \(high), such as \(format(0.25, locale)), or leave it blank."
            : "Enter a whole number from \(low) to \(high), or leave it blank."
    }
}
