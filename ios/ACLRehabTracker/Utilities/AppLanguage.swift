import Foundation

/// The language the app's own text is showing. The app follows the phone's language; there is
/// no in-app picker. English is the development language and the fallback.
enum AppLanguage {
    /// The localization in use: "en", "es", "pt-BR", "vi", "ru", "hi" or "zh-Hans".
    static var current: String {
        Bundle.main.preferredLocalizations.first ?? "en"
    }

    /// The `language` field sent to the Cloud Functions so AI text comes back in the language on
    /// screen. Nil in English: the field is then left out and the request is the same as before.
    static var backendCode: String? {
        let base = current.split(separator: "-").first.map { $0.lowercased() } ?? "en"
        switch base {
        case "es", "pt", "vi", "ru", "hi", "zh": return base
        default: return nil
        }
    }

    static var isEnglish: Bool { backendCode == nil }

    /// A formatter with the same fixed pattern as always in English, and the phone's own order
    /// and wording for the same fields in the other languages.
    static func dateFormatter(english pattern: String, template: String) -> DateFormatter {
        let formatter = DateFormatter()
        if isEnglish {
            formatter.dateFormat = pattern
        } else {
            formatter.setLocalizedDateFormatFromTemplate(template)
        }
        return formatter
    }
}
