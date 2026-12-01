import Foundation

/// How the Measure tab turns a photo into an angle. Stored on the device only.
/// The default is the original method, so nothing changes for anyone who never opens the picker.
enum MeasureMode: String, CaseIterable, Identifiable {
    case standard
    case accurate

    /// `@AppStorage` key. A missing value means `.standard`.
    static let storageKey = "measureMode"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return String(localized: "Standard photo")
        case .accurate: return String(localized: "Whole-body mode")
        }
    }

    /// The name where there is little room (the Method row, History rows). English uses the full
    /// name there too; languages whose full name is too long for those rows give a shorter one.
    var shortTitle: String {
        switch self {
        case .standard: return title
        case .accurate:
            return String(localized: "measureMode.accurate.short", defaultValue: "Whole-body mode",
                          comment: "Short name of Whole-body mode for narrow rows. Must fit beside a Beta tag in about 15 characters.")
        }
    }

    /// Whole-body mode is new and still being tuned, so its name carries a small "Beta" tag.
    var isBeta: Bool { self == .accurate }

    /// The name as VoiceOver should read it.
    var spokenTitle: String { isBeta ? String(localized: "\(title), beta") : title }

    var icon: String {
        switch self {
        case .standard: return "camera"
        case .accurate: return "figure.stand"
        }
    }

    /// One line under the title in the picker.
    var summary: String {
        switch self {
        case .standard:
            return String(localized: "Take a photo of your knee from the side. AI estimates the angle. About 15 seconds.")
        case .accurate:
            return String(localized: "Get your whole body in the photo. Your phone finds your hip, knee and ankle and measures between them.")
        }
    }

    /// Shown on the Measure tab above the shutter.
    func instruction(for type: MeasurementType) -> String {
        switch (self, type) {
        case (.standard, .extension):
            return String(localized: "Straighten your leg as much as possible and capture from the side")
        case (.standard, .flexion):
            return String(localized: "Bend your knee as much as possible and capture from the side")
        case (.accurate, .extension):
            return String(localized: "Step back until your whole body is in the photo, side-on. Then straighten your leg as much as possible")
        case (.accurate, .flexion):
            return String(localized: "Step back until your whole body is in the photo, side-on. Then bend your knee as much as possible")
        }
    }
}
