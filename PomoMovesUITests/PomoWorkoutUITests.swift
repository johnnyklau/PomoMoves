import XCTest

final class PomoWorkoutUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches the app in its UI-testing mode: a fresh in-memory library
    /// with the sample exercises, and no real notifications or Live Activities.
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        return app
    }

    func testLaunchAndLibraryNavigation() throws {
        let app = launchApp()

        let startButton = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] %@", "START")
        ).firstMatch
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))

        app.buttons["Exercises"].tap()
        XCTAssertTrue(app.staticTexts["Exercises"].waitForExistence(timeout: 5))
    }

    func testInsightsButtonOpensInsights() throws {
        let app = launchApp()

        let infoButton = app.buttons["Insights"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 5))
        infoButton.tap()

        XCTAssertTrue(app.staticTexts["Why PomoMoves?"].waitForExistence(timeout: 5))
    }

    func testSkipButtonsAdvanceSession() throws {
        let app = launchApp()

        let startButton = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "START")).firstMatch
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        startButton.tap()

        let skipFocusButton = app.buttons["Skip to exercise"]
        XCTAssertTrue(skipFocusButton.waitForExistence(timeout: 5))
        skipFocusButton.tap()

        XCTAssertTrue(app.staticTexts["YOUR BREAK MOVE"].waitForExistence(timeout: 5))

        let skipBreakButton = app.buttons["Start next focus early"]
        XCTAssertTrue(skipBreakButton.exists)
        skipBreakButton.tap()

        XCTAssertTrue(app.staticTexts["FOCUS · CYCLE 2"].waitForExistence(timeout: 5))
    }

    func testInsightsCloseButtonDismisses() throws {
        let app = launchApp()

        app.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["Why PomoMoves?"].waitForExistence(timeout: 5))

        let closeButton = app.buttons["Close"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        closeButton.tap()

        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "START")).firstMatch.waitForExistence(
                timeout: 5))
    }

    func testTappingEmptySpaceInRowOpensEditor() throws {
        let app = launchApp()

        app.buttons["Exercises"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Squats")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))

        // Tap near the trailing edge of the row — empty space (the Spacer
        // region), not on top of the title/details text or thumbnail.
        let emptySpace = row.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
        emptySpace.tap()

        XCTAssertTrue(app.navigationBars["Edit exercise"].waitForExistence(timeout: 5))
    }
}
