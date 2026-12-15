import Foundation

/// Text a person reads, in their language: `L("Deleted \(count) items")`.
///
/// The English text is the key, with `{0}`, `{1}`… where values go. Translations
/// live in `StorageApp/Localization/<language>.lproj/Localizable.strings`; a key
/// with no translation shows in English. Apple's `String(localized:)` isn't in
/// Foundation on Linux, where the package tests and the xtool builds run, so this
/// does the lookup itself, the same way on every platform.
///
/// Plurals: the first whole number in the text picks the form. A translation may
/// add lines for the forms its language needs, named as in Unicode's plural
/// rules: `"Deleted {0} items#few"`. The line with no ending covers the rest.
///
/// `Tools/l10n/check.py` lists every key and fails when one isn't translated.
public func L(_ text: LocalizedText) -> String {
    text.resolved(language: LocalizedText.appLanguage) {
        let found = Bundle.main.localizedString(forKey: $0, value: LocalizedText.missing, table: nil)
        return found == LocalizedText.missing ? nil : found
    }
}

extension String {
    /// Lowercased to sit inside an English sentence. Other languages keep their
    /// own capitals: German nouns always have them.
    public var midSentence: String {
        LocalizedText.appLanguage == "en" ? lowercased() : self
    }
}

public struct LocalizedText: ExpressibleByStringInterpolation, Sendable {
    let key: String
    let values: [String]
    /// The first whole number among the values, which decides the plural form.
    let count: Int?

    public init(stringLiteral value: String) {
        key = value
        values = []
        count = nil
    }

    public init(stringInterpolation text: StringInterpolation) {
        key = text.key
        values = text.values
        count = text.count
    }

    public struct StringInterpolation: StringInterpolationProtocol {
        var key = ""
        var values: [String] = []
        var count: Int?

        public init(literalCapacity: Int, interpolationCount: Int) {
            key.reserveCapacity(literalCapacity + interpolationCount * 3)
        }

        public mutating func appendLiteral(_ literal: String) { key += literal }

        public mutating func appendInterpolation(_ value: some BinaryInteger) {
            if count == nil { count = Int(clamping: value) }
            // Grouped the reader's way (1,234 or 1.234). Arabic keeps plain Western
            // digits, the same as the byte sizes beside them.
            add(LocalizedText.appLanguage == "ar" ? "\(value)" : Int(clamping: value).formatted())
        }

        public mutating func appendInterpolation(_ value: String) { add(value) }

        private mutating func add(_ value: String) {
            key += "{\(values.count)}"
            values.append(value)
        }
    }

    static let missing = "\u{0}"

    /// The language the app is showing, such as "en" or "ar".
    static let appLanguage = String((Bundle.main.preferredLocalizations.first ?? "en").prefix(2))

    func resolved(language: String, lookup: (String) -> String?) -> String {
        var text = key
        if let count, let form = PluralForm.of(count, language: language), let found = lookup("\(key)#\(form)") {
            text = found
        } else if let found = lookup(key) {
            text = found
        }
        return Self.fill(text, with: values)
    }

    /// Puts each value where its `{n}` is. One pass, so a file name that happens
    /// to contain "{1}" is left as it is.
    static func fill(_ text: String, with values: [String]) -> String {
        guard !values.isEmpty else { return text }
        var result = ""
        var rest = text[...]
        while let open = rest.firstIndex(of: "{") {
            result += rest[..<open]
            let after = rest.index(after: open)
            if let close = rest[after...].firstIndex(of: "}"), let index = Int(rest[after..<close]), values.indices.contains(index) {
                result += values[index]
                rest = rest[rest.index(after: close)...]
            } else {
                result += "{"
                rest = rest[after...]
            }
        }
        return result + rest
    }
}

/// Unicode's plural forms for the languages the app has.
enum PluralForm {
    static func of(_ count: Int, language: String) -> String? {
        let n = count.magnitude
        switch language {
        case "ar":
            switch n {
            case 0: return "zero"
            case 1: return "one"
            case 2: return "two"
            default:
                switch n % 100 {
                case 3...10: return "few"
                case 11...99: return "many"
                default: return nil
                }
            }
        case "de", "en": return n == 1 ? "one" : nil
        default: return nil
        }
    }
}
