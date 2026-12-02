import XCTest

/// Walks the app in each language it is translated into and saves a screenshot of every screen it
/// can reach without the camera or the AI function, so the translations can be looked at.
///
/// Screenshots go to `TEST_RUNNER_SHOTS_DIR` (default /tmp/acl-l10n-shots), named `<language>-<screen>.png`.
/// The result screens need the same photos as `AccurateModeUITests` (`TEST_RUNNER_PHOTO_DIR`);
/// without them those screens are left out.
/// `TEST_RUNNER_L10N_LANGS=es,ru` limits the run to some languages.
final class LocalizationUITests: XCTestCase {
    private var app: XCUIApplication!

    private struct Language {
        let code: String      // AppleLanguages value
        let locale: String    // AppleLocale value
        let profile: String   // the avatar button's VoiceOver name
        let measure: String   // the Measure tab
        let consentTitle: String
        let tabs: [String]    // Home, Measure, History, Progress
        let save: String
        let delete: String
    }

    private static let languages = [
        Language(code: "en", locale: "en_US", profile: "Profile", measure: "Measure", consentTitle: "AI Photo Analysis", tabs: ["Home", "Measure", "History", "Progress"], save: "Save", delete: "Delete"),
        Language(code: "es", locale: "es_MX", profile: "Perfil", measure: "Medir", consentTitle: "Análisis de fotos con IA", tabs: ["Inicio", "Medir", "Historial", "Progreso"], save: "Guardar", delete: "Eliminar"),
        Language(code: "pt-BR", locale: "pt_BR", profile: "Perfil", measure: "Medir", consentTitle: "Análise de fotos com IA", tabs: ["Início", "Medir", "Histórico", "Progresso"], save: "Salvar", delete: "Excluir"),
        Language(code: "vi", locale: "vi_VN", profile: "Hồ sơ", measure: "Đo", consentTitle: "Phân tích ảnh bằng AI", tabs: ["Trang chủ", "Đo", "Lịch sử", "Tiến độ"], save: "Lưu", delete: "Xóa"),
        Language(code: "ru", locale: "ru_RU", profile: "Профиль", measure: "Измерение", consentTitle: "Анализ фото с помощью ИИ", tabs: ["Главная", "Измерение", "История", "Прогресс"], save: "Сохранить", delete: "Удалить"),
        Language(code: "hi", locale: "hi_IN", profile: "प्रोफ़ाइल", measure: "मापें", consentTitle: "AI से फ़ोटो की जाँच", tabs: ["होम", "मापें", "इतिहास", "प्रगति"], save: "सेव करें", delete: "डिलीट करें"),
        Language(code: "zh-Hans", locale: "zh_CN", profile: "个人资料", measure: "测量", consentTitle: "AI 照片分析", tabs: ["首页", "测量", "历史", "进度"], save: "保存", delete: "删除"),
    ]

    private var photoDir: String? { ProcessInfo.processInfo.environment["PHOTO_DIR"] }
    private var shotsDir: String { ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? "/tmp/acl-l10n-shots" }
    /// `TEST_RUNNER_L10N_STOREFRONT=CHN` runs the walk as the China mainland App Store version.
    private var storefront: String? { ProcessInfo.processInfo.environment["L10N_STOREFRONT"] }
    private var isChina: Bool { storefront == "CHN" }
    private static let seatedKeypoints = "0.4031,0.4318,0.5603,0.4702,0.5479,0.6936"

    private var selected: [Language] {
        guard let raw = ProcessInfo.processInfo.environment["L10N_LANGS"], !raw.isEmpty else { return Self.languages }
        let wanted = Set(raw.split(separator: ",").map(String.init))
        return Self.languages.filter { wanted.contains($0.code) }
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(atPath: shotsDir, withIntermediateDirectories: true)
    }

    @MainActor
    private func launch(_ language: Language, _ args: [String]) {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language.code))", "-AppleLocale", language.locale] + args
            + (storefront.map { ["-testStorefront", $0] } ?? [])
        app.launch()
    }

    @MainActor
    private func shot(_ language: Language, _ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let image = XCUIScreen.main.screenshot()
        try? image.pngRepresentation.write(to: URL(fileURLWithPath: "\(shotsDir)/\(language.code)-\(name).png"))
    }

    /// A tab by position. The iPhone has a tab bar; the iPad shows the tabs as buttons at the top.
    @MainActor
    private func tab(_ index: Int, _ language: Language) -> XCUIElement {
        let bar = app.tabBars.buttons
        if bar.count > 0 { return bar.element(boundBy: index) }
        return app.buttons[language.tabs[index]].firstMatch
    }

    private func photo(_ name: String) -> String? {
        guard let photoDir else { return nil }
        let path = "\(photoDir)/\(name)"
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    @MainActor
    func testOnboardingInEveryLanguage() {
        for language in selected {
            launch(language, ["-onboardingComplete", "NO"])

            // Welcome: its only button is "Get Started".
            let start = app.buttons.firstMatch
            XCTAssertTrue(start.waitForExistence(timeout: 30), "\(language.code): welcome screen")
            Thread.sleep(forTimeInterval: 1)
            shot(language, "01-welcome")
            start.tap()

            let field = app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5), "\(language.code): name screen")
            field.tap()
            field.typeText("Sam")
            shot(language, "02-name")
            app.buttons["continueButton"].tap()

            // Injury: two knee buttons, five injury types, then the arrow.
            XCTAssertTrue(app.buttons.element(boundBy: 7).waitForExistence(timeout: 5), "\(language.code): injury screen")
            shot(language, "03-injury")
            // The arrow has no name: it is the lowest button on the screen.
            let arrow = app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.minY < $1.frame.minY }
            arrow?.tap()

            Thread.sleep(forTimeInterval: 1.5)
            shot(language, "04-surgery-date")
        }
    }

    @MainActor
    func testMainScreensInEveryLanguage() {
        for language in selected {
            launch(language, ["-onboardingComplete", "YES", "-aiAnalysisConsented", "YES", "-resetMeasureMode", "YES"])
            XCTAssertTrue(app.buttons[language.tabs[0]].firstMatch.waitForExistence(timeout: 30), "\(language.code): main tabs")
            for name in language.tabs {
                XCTAssertTrue(app.buttons[name].firstMatch.exists, "\(language.code): a tab is named \(name)")
            }
            Thread.sleep(forTimeInterval: 3)
            shot(language, "10-home")

            let avatar = app.buttons[language.profile]
            XCTAssertTrue(avatar.exists, "\(language.code): the avatar button is named \(language.profile)")
            if avatar.exists {
                avatar.tap()
                Thread.sleep(forTimeInterval: 2)
                shot(language, "11-profile")
                app.swipeUp()
                shot(language, "12-profile-bottom")
                app.navigationBars.buttons.firstMatch.tap()
            }

            tab(1, language).tap()
            XCTAssertTrue(app.buttons["measureMode.row"].waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 2)
            shot(language, "20-measure-standard")

            app.buttons["measureMode.row"].tap()
            XCTAssertTrue(app.buttons["measureMode.done"].waitForExistence(timeout: 5))
            shot(language, "21-method-chooser")
            // In the China mainland store there are no method cards, only the explanation.
            XCTAssertEqual(app.buttons["measureMode.standard"].exists, !isChina, "\(language.code): Standard photo card")
            if app.buttons["measureMode.accurate"].exists { app.buttons["measureMode.accurate"].tap() }
            app.swipeUp()
            shot(language, "22-method-chooser-bottom")
            app.buttons["measureMode.done"].tap()

            // First time in Whole-body mode: the pose guide opens by itself.
            XCTAssertTrue(app.buttons["poseGuide.done"].waitForExistence(timeout: 5))
            shot(language, "23-pose-guide")
            app.swipeUp()
            shot(language, "24-pose-guide-bottom")
            app.buttons["poseGuide.done"].tap()
            Thread.sleep(forTimeInterval: 1)
            app.buttons["measure.selfTimer"].tap()
            shot(language, "25-measure-whole-body")

            tab(2, language).tap()
            Thread.sleep(forTimeInterval: 3)
            shot(language, "30-history")
            tab(3, language).tap()
            Thread.sleep(forTimeInterval: 3)
            shot(language, "40-progress")
            app.swipeUp()
            shot(language, "41-progress-bottom")
        }
    }

    @MainActor
    func testConsentInEveryLanguage() {
        for language in selected {
            launch(language, ["-onboardingComplete", "YES", "-aiAnalysisConsented", "NO", "-resetMeasureMode", "YES", "-startTab", "Measure"])
            let capture = app.buttons["measure.capture"]
            XCTAssertTrue(capture.waitForExistence(timeout: 30))
            Thread.sleep(forTimeInterval: 3)
            capture.tap()
            if isChina {
                // No AI is used there, so there is no AI consent to ask for.
                XCTAssertFalse(app.staticTexts[language.consentTitle].waitForExistence(timeout: 5), "\(language.code): no AI consent sheet in the China store")
                shot(language, "50-no-consent")
                continue
            }
            XCTAssertTrue(app.staticTexts[language.consentTitle].waitForExistence(timeout: 5), "\(language.code): consent sheet")
            shot(language, "50-consent")
            app.swipeUp()
            shot(language, "51-consent-bottom")
        }
    }

    @MainActor
    func testResultScreensInEveryLanguage() throws {
        guard let seated = photo("seated.jpg"), let closeup = photo("closeup.jpg") else {
            throw XCTSkip("Set TEST_RUNNER_PHOTO_DIR to capture the result screens.")
        }
        let base = ["-onboardingComplete", "YES", "-aiAnalysisConsented", "YES", "-startTab", "Measure", "-measureMode", "accurate"]
        for language in selected {
            // A normal Whole-body result.
            launch(language, base + ["-testPhoto", seated, "-testKeypoints", Self.seatedKeypoints, "-testInjuredKnee", "right"])
            XCTAssertTrue(app.staticTexts["measure.angle"].waitForExistence(timeout: 40), "\(language.code): result")
            shot(language, "60-result")

            // The photo shows the other side from the knee in the profile.
            launch(language, base + ["-testPhoto", seated, "-testKeypoints", Self.seatedKeypoints, "-testInjuredKnee", "left"])
            XCTAssertTrue(app.staticTexts["measure.accurateNote"].waitForExistence(timeout: 40), "\(language.code): wrong-side note")
            shot(language, "61-result-wrong-side")

            // A close-up: no whole leg to find.
            launch(language, base + ["-testPhoto", closeup])
            XCTAssertTrue(app.staticTexts["retake.message"].waitForExistence(timeout: 40), "\(language.code): retake screen")
            XCTAssertEqual(app.buttons["retake.useStandard"].exists, !isChina, "\(language.code): Standard photo fallback")
            shot(language, "62-retake")
        }
    }

    /// The Home card that counts down to a surgery date in the future, for 1, 2, 5 and 21 days
    /// (the forms that differ in languages with several plurals).
    @MainActor
    func testSurgeryCountdownInEveryLanguage() {
        for language in selected {
            for days in [1, 2, 5, 21] {
                launch(language, ["-onboardingComplete", "YES", "-testDaysUntilSurgery", "\(days)"])
                XCTAssertTrue(app.buttons[language.profile].waitForExistence(timeout: 30), "\(language.code): home")
                XCTAssertTrue(app.staticTexts["\(days)"].waitForExistence(timeout: 15), "\(language.code): countdown shows \(days)")
                shot(language, "13-surgery-in-\(days)")
            }
        }
    }

    /// An error alert, the delete-account question, the "saved" banner and the delete-measurement
    /// question. Saves one Whole-body measurement under the simulator's own anonymous user and
    /// deletes it again, so it only runs with `TEST_RUNNER_ACL_NETWORK=1`.
    @MainActor
    func testAlertsAndSaveInEveryLanguage() throws {
        guard ProcessInfo.processInfo.environment["ACL_NETWORK"] == "1" else {
            throw XCTSkip("Set TEST_RUNNER_ACL_NETWORK=1 to save and delete a measurement.")
        }
        guard let seated = photo("seated.jpg") else { throw XCTSkip("Set TEST_RUNNER_PHOTO_DIR.") }
        let main = ["-onboardingComplete", "YES", "-aiAnalysisConsented", "YES"]
        for language in selected {
            // The simulator has no camera, so the shutter in Standard photo ends in an error alert.
            launch(language, main + ["-resetMeasureMode", "YES", "-startTab", "Measure"])
            let capture = app.buttons["measure.capture"]
            XCTAssertTrue(capture.waitForExistence(timeout: 30))
            Thread.sleep(forTimeInterval: 4)
            capture.tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10), "\(language.code): error alert")
            shot(language, "70-error-alert")

            // Delete account: look at the question, then quit without answering it.
            launch(language, main)
            let avatar = app.buttons[language.profile]
            XCTAssertTrue(avatar.waitForExistence(timeout: 30))
            Thread.sleep(forTimeInterval: 2)
            avatar.tap()
            Thread.sleep(forTimeInterval: 2)
            app.swipeUp()
            let lowest = app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.minY < $1.frame.minY }
            lowest?.tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "\(language.code): delete account question")
            shot(language, "71-delete-account")

            // Save a Whole-body measurement: the banner shows for two seconds.
            launch(language, main + ["-startTab", "Measure", "-measureMode", "accurate",
                                     "-testPhoto", seated, "-testKeypoints", Self.seatedKeypoints, "-testInjuredKnee", "right"])
            XCTAssertTrue(app.staticTexts["measure.angle"].waitForExistence(timeout: 40))
            app.buttons[language.save].tap()
            XCTAssertTrue(app.buttons["measureMode.row"].waitForExistence(timeout: 40), "\(language.code): saved")
            let banner = XCUIScreen.main.screenshot()
            try? banner.pngRepresentation.write(to: URL(fileURLWithPath: "\(shotsDir)/\(language.code)-72-saved-banner.png"))

            // History: look at the delete question, then delete what was just saved.
            deleteNewestMeasurement(language, shotName: "73-delete-measurement")
        }
    }

    /// Swipes the newest History row, taps Delete and confirms.
    @MainActor
    private func deleteNewestMeasurement(_ language: Language, shotName: String?) {
        tab(2, language).tap()
        let row = app.staticTexts.matching(identifier: "history.rowTime").firstMatch
        guard row.waitForExistence(timeout: 40) else {
            shot(language, "73-history-did-not-load")
            XCTFail("\(language.code): no History rows")
            return
        }
        Thread.sleep(forTimeInterval: 2)
        // Drag across the whole row: a short swipe on the small time label can register as a tap.
        let y = row.frame.midY / app.frame.height
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: y))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y)))
        let swipeDelete = app.buttons[language.delete].firstMatch
        guard swipeDelete.waitForExistence(timeout: 5) else {
            shot(language, "73-no-delete-button")
            XCTFail("\(language.code): no Delete button after swiping the row")
            return
        }
        swipeDelete.tap()
        Thread.sleep(forTimeInterval: 1)
        if let shotName { shot(language, shotName) }
        let confirm = app.buttons.matching(NSPredicate(format: "label == %@", language.delete)).allElementsBoundByIndex.last
        confirm?.tap()
        Thread.sleep(forTimeInterval: 3)
    }

    /// Clean-up helper: deletes the newest measurement of the simulator's own anonymous user.
    /// Only runs with `TEST_RUNNER_ACL_DELETE_NEWEST=1`.
    @MainActor
    func testDeleteNewestMeasurement() throws {
        guard ProcessInfo.processInfo.environment["ACL_DELETE_NEWEST"] == "1" else {
            throw XCTSkip("Set TEST_RUNNER_ACL_DELETE_NEWEST=1 to delete the newest measurement.")
        }
        let language = selected[0]
        launch(language, ["-onboardingComplete", "YES"])
        XCTAssertTrue(app.buttons[language.profile].waitForExistence(timeout: 30))
        deleteNewestMeasurement(language, shotName: nil)
    }

    /// The date and time formats and the stored English values must not leak into other languages,
    /// and English must keep its exact wording.
    @MainActor
    func testEnglishWordingIsUnchanged() {
        launch(Self.languages[0], ["-onboardingComplete", "YES", "-aiAnalysisConsented", "YES", "-measureMode", "accurate", "-startTab", "Measure", "-resetSelfTimer", "YES"])
        let row = app.buttons["measureMode.row"]
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        XCTAssertEqual(row.label, "Measuring method: Whole-body mode, beta")
        XCTAssertEqual(app.buttons["measure.selfTimer"].label, "Self-timer off")
        XCTAssertEqual(app.staticTexts["measure.instruction"].label,
                       "Step back until your whole body is in the photo, side-on. Then straighten your leg as much as possible")
        for tab in ["Home", "Measure", "History", "Progress"] {
            XCTAssertTrue(app.buttons[tab].firstMatch.exists, tab)
        }
    }
}
