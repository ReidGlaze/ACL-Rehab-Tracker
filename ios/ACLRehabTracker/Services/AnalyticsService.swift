import Foundation
import FirebaseAnalytics

/// Funnel events for understanding where users drop off.
///
/// Privacy: never log angles, names, injury details, surgery dates, or error text here.
/// Only counts and outcomes, so the App Store privacy label stays "usage data" only.
/// Event and parameter names must match the Android `AnalyticsService` so both platforms
/// report into the same GA4 reports.
enum AnalyticsService {
    enum Source: String {
        case camera
        case library
    }

    enum FailureStage: String {
        case capture
        case analysis
        case save
    }

    /// Every event goes through here. Debug builds also note the event's name (never its
    /// parameters) in the debug event log, so tests can see what was logged.
    private static func logEvent(_ name: String, parameters: [String: Any]?) {
        #if DEBUG
        DebugEventLog.record("ACL_ANALYTICS \(name)")
        #endif
        Analytics.logEvent(name, parameters: parameters)
    }

    static func onboardingCompleted() {
        logEvent("onboarding_complete", parameters: nil)
    }

    static func aiConsent(accepted: Bool) {
        logEvent("ai_consent", parameters: ["accepted": accepted ? "true" : "false"])
    }

    static func measurementStarted(type: MeasurementType, source: Source) {
        logEvent("measurement_started", parameters: [
            "measurement_type": type.rawValue,
            "source": source.rawValue,
        ])
    }

    static func measurementAnalyzed(type: MeasurementType, source: Source) {
        logEvent("measurement_analyzed", parameters: [
            "measurement_type": type.rawValue,
            "source": source.rawValue,
        ])
    }

    static func measurementFailed(type: MeasurementType, source: Source?, stage: FailureStage) {
        var params: [String: Any] = [
            "measurement_type": type.rawValue,
            "stage": stage.rawValue,
        ]
        if let source { params["source"] = source.rawValue }
        logEvent("measurement_failed", parameters: params)
    }

    static func measurementRetaken(type: MeasurementType) {
        logEvent("measurement_retake", parameters: ["measurement_type": type.rawValue])
    }

    /// `saveCount` is the user's lifetime saved-measurement count, so GA can show
    /// how many users get to their 2nd, 5th, 10th measurement.
    static func measurementSaved(type: MeasurementType, saveCount: Int) {
        logEvent("measurement_saved", parameters: [
            "measurement_type": type.rawValue,
            "save_count": saveCount,
        ])
    }

    /// The user switched measuring method in the chooser.
    static func measureModeSelected(_ mode: MeasureMode) {
        logEvent("measure_mode_selected", parameters: ["mode": mode.rawValue])
    }

    /// How an Accurate-mode photo ended: measured, measured_unchecked, no_leg or check_failed.
    static func accurateModeOutcome(_ outcome: String) {
        logEvent("accurate_mode_outcome", parameters: ["outcome": outcome])
    }

    /// The Accurate-mode self-timer was set to 0 (off), 5 or 10 seconds.
    static func selfTimerChanged(seconds: Int) {
        logEvent("self_timer_changed", parameters: ["seconds": seconds])
    }

    /// SwiftUI tabs don't trigger automatic screen tracking, so log them explicitly.
    static func screenViewed(_ name: String) {
        logEvent(AnalyticsEventScreenView, parameters: [
            AnalyticsParameterScreenName: name,
            AnalyticsParameterScreenClass: name,
        ])
    }
}
