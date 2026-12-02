import XCTest

/// Local mode: the China mainland App Store version on a phone that cannot reach the app's online
/// storage keeps everything on the phone. Everyone else must behave exactly as before.
///
/// Debug launch arguments used here:
///   -testStorefront CHN|USA        stands in for the App Store's answer
///   -simulateFirebaseBlocked YES   a new sign-in fails at once
///   -simulateNoFirebaseUser YES    hides the simulator's own signed-in user (a phone that never signed in)
///   -resetLocalData YES            forgets local mode and deletes the local files
///   -resetOnboarding YES           forgets that onboarding was finished
///   -localStoreSelfTest YES        runs the LocalStore checks and shows the result
///   -forcePhotoCheck YES           turns the (normally off) AI photo check on
///   -debugEventLog <file>          appends one line per AI request and analytics event
///
/// The photo test needs `TEST_RUNNER_PHOTO_DIR` with seated.jpg, as in `AccurateModeUITests`.
/// Screenshots go to `TEST_RUNNER_SHOTS_DIR` (default /tmp/acl-local-mode-shots).
final class ChinaLocalModeUITests: XCTestCase {
    private var app: XCUIApplication!

    private var photoDir: String? { ProcessInfo.processInfo.environment["PHOTO_DIR"] }
    private var shotsDir: String { ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? "/tmp/acl-local-mode-shots" }
    private static let seatedKeypoints = "0.4031,0.4318,0.5603,0.4702,0.5479,0.6936"

    private static let china = ["-testStorefront", "CHN"]
    private static let usa = ["-testStorefront", "USA"]
    private static let blockedNewPhone = ["-simulateFirebaseBlocked", "YES", "-simulateNoFirebaseUser", "YES"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(atPath: shotsDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        // Leave the simulator as it was: not in local mode, no local files.
        MainActor.assumeIsolated {
            app?.terminate()
            let cleanup = XCUIApplication()
            cleanup.launchArguments = ["-resetLocalData", "YES", "-onboardingComplete", "YES"]
            cleanup.launch()
            _ = cleanup.wait(for: .runningForeground, timeout: 10)
            Thread.sleep(forTimeInterval: 2)
            cleanup.terminate()
        }
    }

    /// The file the app's debug event log is appended to during the current test.
    private var eventLogPath: String { "\(shotsDir)/events-\(name.split(separator: " ").last?.dropLast() ?? "test").log" }

    private func startEventLog() {
        try? FileManager.default.removeItem(atPath: eventLogPath)
    }

    private func eventLog() -> String {
        (try? String(contentsOfFile: eventLogPath, encoding: .utf8)) ?? ""
    }

    @MainActor
    private func launch(_ args: [String]) {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-debugEventLog", eventLogPath] + args
        app.launch()
    }

    /// Feeds the seated photo to Whole-body mode and waits for what comes next: the result, or
    /// the retake screen when a photo check turned it down.
    @MainActor
    private func measureSeatedPhoto(_ args: [String]) throws {
        guard let photoDir, FileManager.default.fileExists(atPath: "\(photoDir)/seated.jpg") else {
            throw XCTSkip("Set TEST_RUNNER_PHOTO_DIR to run the measuring part.")
        }
        launch(args + ["-onboardingComplete", "YES", "-startTab", "Measure", "-measureMode", "accurate",
                       "-testPhoto", "\(photoDir)/seated.jpg", "-testKeypoints", Self.seatedKeypoints, "-testInjuredKnee", "right"])
        let angle = app.staticTexts["measure.angle"]
        let retake = app.staticTexts["retake.message"]
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline, !angle.exists, !retake.exists { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertTrue(angle.exists || retake.exists, "Whole-body mode gave a result or asked for a retake")
    }

    @MainActor
    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(shotsDir)/\(name).png"))
    }

    private var tabBar: XCUIElementQuery { app.tabBars.buttons }

    /// Welcome, name, injury and surgery date, then "Start Tracking".
    @MainActor
    private func walkOnboarding() {
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30), "Welcome screen")
        start.tap()
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Sam")
        app.buttons["continueButton"].tap()
        XCTAssertTrue(app.staticTexts["Which knee was injured?"].waitForExistence(timeout: 5))
        let arrow = app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.minY < $1.frame.minY }
        arrow?.tap()
        let track = app.buttons["Start Tracking"]
        XCTAssertTrue(track.waitForExistence(timeout: 5))
        track.tap()
    }

    /// Measures the seated photo in Whole-body mode and saves it.
    @MainActor
    private func measureAndSave(_ base: [String]) throws {
        guard let photoDir, FileManager.default.fileExists(atPath: "\(photoDir)/seated.jpg") else {
            throw XCTSkip("Set TEST_RUNNER_PHOTO_DIR to run the measuring part.")
        }
        // No `-onboardingComplete` here: onboarding was finished for real, and the argument would
        // stop "Delete All Data" from sending the app back to the welcome screen.
        launch(base + ["-startTab", "Measure",
                       "-testPhoto", "\(photoDir)/seated.jpg", "-testKeypoints", Self.seatedKeypoints, "-testInjuredKnee", "right"])
        XCTAssertTrue(app.staticTexts["measure.angle"].waitForExistence(timeout: 40), "A Whole-body result")
        XCTAssertFalse(app.staticTexts["AI Photo Analysis"].exists, "No AI consent in the China store")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Measurement saved!"].waitForExistence(timeout: 20), "Saved without any online storage")
    }

    @MainActor
    private func swipeNewestRowAndDelete() {
        let row = app.staticTexts.matching(identifier: "history.rowTime").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 1.5)
        let y = row.frame.midY / app.frame.height
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: y))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y)))
        let swipeDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5))
        swipeDelete.tap()
        Thread.sleep(forTimeInterval: 1)
        app.buttons.matching(NSPredicate(format: "label == %@", "Delete")).allElementsBoundByIndex.last?.tap()
    }

    // MARK: - China store, storage unreachable, a phone that never signed in: local mode

    @MainActor
    func testChinaBlocked_EverythingWorksOnThePhone() throws {
        // The AI photo check is forced on for the whole flow, to show it is stopped, not sent.
        let base = Self.china + Self.blockedNewPhone + ["-forcePhotoCheck", "YES"]
        startEventLog()

        // Onboarding finishes (today it cannot), with no "Unable to connect" alert.
        launch(base + ["-resetLocalData", "YES", "-resetOnboarding", "YES", "-resetMeasureMode", "YES"])
        walkOnboarding()
        XCTAssertTrue(tabBar["Home"].waitForExistence(timeout: 20), "Onboarding completes in local mode")
        XCTAssertFalse(app.alerts.firstMatch.exists, "No connection error in the China store")
        XCTAssertTrue(app.staticTexts["Hey, Sam"].waitForExistence(timeout: 10), "The profile was saved on the phone")
        shot("local-01-home-after-onboarding")

        // Whole-body measure and save.
        try measureAndSave(base)
        shot("local-02-saved")

        // History: the measurement, its photo from disk, and the note that it is on this phone only.
        tabBar["History"].tap()
        let rows = app.staticTexts.matching(identifier: "history.rowTime")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20), "The saved measurement is listed")
        XCTAssertEqual(rows.count, 1)
        XCTAssertTrue(app.descendants(matching: .any)["history.localOnly"].exists, "Saved on this phone only")
        shot("local-03-history")

        // Progress counts it.
        tabBar["Progress"].tap()
        XCTAssertTrue(app.staticTexts["Total Measurements"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["1"].exists, "Progress shows one measurement")
        shot("local-04-progress")

        // It is still there after the app is closed and opened again.
        launch(base + ["-startTab", "History"])
        XCTAssertTrue(app.staticTexts.matching(identifier: "history.rowTime").firstMatch.waitForExistence(timeout: 20), "Kept across launches")

        // Delete one.
        swipeNewestRowAndDelete()
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 10), "Deleting one empties the list")
        shot("local-05-history-after-delete")

        // Save another, then delete all data from Profile.
        try measureAndSave(base)
        tabBar["Home"].tap()
        app.buttons["Profile"].tap()
        let delete = app.buttons["profile.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10))
        app.swipeUp()
        XCTAssertEqual(delete.label, "Delete All Data")
        XCTAssertTrue(app.descendants(matching: .any)["profile.localOnly"].exists)
        shot("local-06-profile")
        delete.tap()
        XCTAssertTrue(app.alerts["Delete all data?"].waitForExistence(timeout: 5))
        shot("local-07-delete-all-question")
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 15), "Back to the welcome screen")

        // No AI request left the app at any point, although the photo check was attempted, and the
        // funnel events were logged with no signed-in user.
        let log = eventLog()
        XCTAssertFalse(log.contains("ACL_AI_REQUEST sent"), "No AI request in the China store:\n\(log)")
        XCTAssertTrue(log.contains("ACL_AI_REQUEST blocked checkKneePhoto"), "The photo check was stopped where requests are built:\n\(log)")
        for event in ["onboarding_complete", "measurement_started", "measurement_analyzed", "measurement_saved", "screen_view"] {
            XCTAssertTrue(log.contains("ACL_ANALYTICS \(event)"), "Analytics logged \(event) in local mode:\n\(log)")
        }

        // Nothing is left.
        launch(base + ["-onboardingComplete", "YES", "-startTab", "History"])
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 20), "Delete all data removed the measurements")
        tabBar["Home"].tap()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 10), "Delete all data removed the profile")
    }

    // MARK: - China store, storage reachable: the existing online path

    @MainActor
    func testChinaNotBlocked_UsesTheOnlinePath() {
        launch(Self.china + ["-resetLocalData", "YES", "-onboardingComplete", "YES", "-startTab", "History"])
        XCTAssertTrue(tabBar["History"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts.matching(identifier: "history.rowTime").firstMatch.waitForExistence(timeout: 30), "The account's online measurements are listed")
        XCTAssertFalse(app.descendants(matching: .any)["history.localOnly"].exists, "Not local mode when sign-in works")
        shot("china-online-history")
        tabBar["Home"].tap()
        app.buttons["Profile"].tap()
        let delete = app.buttons["profile.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10))
        XCTAssertEqual(delete.label, "Delete Account", "The online profile screen")
    }

    // MARK: - China store, storage reachable, photo check forced on: still no AI request

    @MainActor
    func testChinaNotBlocked_PhotoCheckForced_SendsNoAIRequest() throws {
        startEventLog()
        try measureSeatedPhoto(Self.china + ["-forcePhotoCheck", "YES", "-resetLocalData", "YES"])
        XCTAssertTrue(app.staticTexts["measure.angle"].exists, "Measured on the phone; a stopped check never asks for a retake")
        XCTAssertTrue(app.buttons["Save"].exists)
        let log = eventLog()
        XCTAssertFalse(log.contains("ACL_AI_REQUEST sent"), "No AI request in the China store:\n\(log)")
        XCTAssertTrue(log.contains("ACL_AI_REQUEST blocked checkKneePhoto"), log)
        shot("china-online-photo-check-forced")
    }

    // MARK: - Outside China, photo check forced on: the request is sent, as it would be

    @MainActor
    func testUSA_PhotoCheckForced_SendsTheRequest() throws {
        startEventLog()
        try measureSeatedPhoto(Self.usa + ["-forcePhotoCheck", "YES", "-resetLocalData", "YES"])
        let log = eventLog()
        XCTAssertTrue(log.contains("ACL_AI_REQUEST sent checkKneePhoto"), "Outside China the photo check goes out:\n\(log)")
        XCTAssertFalse(log.contains("ACL_AI_REQUEST blocked"), log)
        shot("usa-photo-check-forced")
    }

    // MARK: - Outside China, storage unreachable: unchanged (the alert, and onboarding cannot finish)

    @MainActor
    func testUSABlocked_BehavesAsBefore() {
        launch(Self.usa + Self.blockedNewPhone + ["-resetLocalData", "YES", "-resetOnboarding", "YES"])
        let alert = app.alerts["Error"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20), "The connection alert, as before")
        XCTAssertTrue(alert.staticTexts["Unable to connect. Please check your internet connection and try again."].exists)
        shot("usa-blocked-alert")
        alert.buttons["OK"].tap()

        walkOnboarding()
        XCTAssertFalse(tabBar["Home"].waitForExistence(timeout: 6), "Onboarding still cannot finish without a user, as before")
        // As before, the last step's button just keeps spinning.
        XCTAssertTrue(app.pickerWheels.firstMatch.exists, "Still on the last onboarding step")
        XCTAssertFalse(app.buttons["Start Tracking"].exists, "Its button shows the spinner, as before")
        shot("usa-blocked-stuck")

        // And the phone did not go into local mode.
        launch(Self.usa + ["-onboardingComplete", "YES", "-startTab", "History"])
        XCTAssertTrue(tabBar["History"].waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 4)
        XCTAssertFalse(app.descendants(matching: .any)["history.localOnly"].exists)
    }

    // MARK: - Upgrade: a user who is already signed in, now in the China store with storage unreachable

    @MainActor
    func testExistingUserInChinaBlocked_StaysOnline() {
        launch(Self.china + ["-simulateFirebaseBlocked", "YES", "-resetLocalData", "YES", "-onboardingComplete", "YES", "-startTab", "History"])
        XCTAssertTrue(tabBar["History"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts.matching(identifier: "history.rowTime").firstMatch.waitForExistence(timeout: 30), "The existing user's measurements still show")
        XCTAssertFalse(app.descendants(matching: .any)["history.localOnly"].exists, "An existing user never enters local mode")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        shot("upgrade-existing-user-history")

        // Still not local on the next launch either.
        launch(Self.china + ["-simulateFirebaseBlocked", "YES", "-onboardingComplete", "YES", "-startTab", "History"])
        XCTAssertTrue(tabBar["History"].waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 4)
        XCTAssertFalse(app.descendants(matching: .any)["history.localOnly"].exists)
    }

    // MARK: - LocalStore checks (save/load, delete, damaged file, photo round trip)

    @MainActor
    func testLocalStoreSelfTest() {
        launch(["-localStoreSelfTest", "YES"])
        let result = app.staticTexts["localStoreSelfTest.result"]
        XCTAssertTrue(result.waitForExistence(timeout: 30))
        XCTAssertTrue(result.label.hasPrefix("PASS"), result.label)
    }
}
