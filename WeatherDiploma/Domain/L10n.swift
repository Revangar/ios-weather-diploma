import Foundation

/// Localized UI strings use stable source-language keys in Localizable.strings.
/// Never use this for API field names, accessibility identifiers, or persistence keys.
enum L10n {
    static func tr(_ key: String) -> String {
        NSLocalizedString(
            key,
            tableName: "Localizable",
            bundle: .main,
            value: key,
            comment: ""
        )
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(
            format: tr(key),
            locale: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "ru"),
            arguments: arguments
        )
    }

    /// ICU/CLDR plural rules are provided by ru/en Localizable.stringsdict.
    static func cityCount(_ count: Int) -> String {
        String.localizedStringWithFormat(
            NSLocalizedString("city.count", tableName: "Localizable", bundle: .main,
                              value: "%d городов", comment: "Plural number of cities"),
            count
        )
    }
}
