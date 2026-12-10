import XCTest

/// App Store screenshots. Skipped unless `TEST_RUNNER_STORE_SCREENSHOTS=1` is set; `tools/store-screenshots.sh`
/// runs it and exports the attachments. The app starts from `StoreFixture` (fixed games and Journal).
@MainActor
final class StoreScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SCREENSHOTS"] != nil, "store screenshots only")
        continueAfterFailure = false
    }

    private func launch(_ fixture: String, _ look: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestSkipFirstNight", "-uiTestStoreFixture", fixture, "-uiTestAppearance", look,
                               "-uiTestPasteGrid", "fixture"]
        app.launch()
        return app
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func shot(_ name: String, _ app: XCUIApplication) {
        Thread.sleep(forTimeInterval: 1.0) // animations settle
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func resumeGame(_ app: XCUIApplication) {
        let card = element("continueCard", in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(element("gameView", in: app).waitForExistence(timeout: 5))
    }

    /// Selects a placed digit, so the board shows its same-digit highlight.
    private func selectDigit(_ digit: Int, in app: XCUIApplication) {
        let cell = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cell_' AND label ENDSWITH %@", "value \(digit)")).element(boundBy: 2)
        XCTAssertTrue(cell.waitForExistence(timeout: 3))
        cell.tap()
    }

    /// Opens the hint and steps to "Why", where the technique is named and explained.
    private func openHint(in app: XCUIApplication) {
        app.buttons["tool_hint"].tap()
        let next = app.buttons["hint_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        next.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        next.tap()
        XCTAssertTrue(app.buttons["hint_lesson"].waitForExistence(timeout: 3) || app.buttons["hint_apply"].waitForExistence(timeout: 3))
    }

    func test01ImportCheck() {
        let app = launch("hint")
        let button = app.buttons["importPuzzleButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        app.buttons["importPaste"].tap()
        XCTAssertTrue(element("importReview", in: app).waitForExistence(timeout: 5))
        shot("01-import-check", app)
    }

    func test02HintTechnique() {
        let app = launch("hint")
        resumeGame(app)
        openHint(in: app)
        XCTAssertTrue(app.buttons["hint_lesson"].exists, "a named technique, not a mistake")
        shot("02-hint-technique", app)
    }

    func test03HintMistake() {
        let app = launch("mistake")
        resumeGame(app)
        openHint(in: app)
        XCTAssertFalse(app.buttons["hint_lesson"].exists, "a mistake comes before any technique")
        shot("03-hint-mistake", app)
    }

    func test04Learn() {
        let app = launch("play")
        app.buttons["tab_learn"].tap()
        XCTAssertTrue(element("learnView", in: app).waitForExistence(timeout: 5))
        shot("04-learn", app)
    }

    func test05Levels() {
        let app = launch("play")
        XCTAssertTrue(element("continueCard", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["difficulty_master"].exists)
        shot("05-levels", app)
    }

    func test06NightLowestGlow() {
        let app = launch("play", "night")
        resumeGame(app)
        selectDigit(5, in: app)
        shot("06-night-lowest-glow", app)
    }

    func test07Journal() {
        let app = launch("play")
        app.buttons["tab_journal"].tap()
        XCTAssertTrue(element("journalView", in: app).waitForExistence(timeout: 5))
        shot("07-journal", app)
    }

    func test08GameLight() {
        let app = launch("play")
        resumeGame(app)
        selectDigit(5, in: app)
        shot("08-game-light", app)
    }
}
