import XCTest

/// Taps through the app the way a person would. All but two tests use made-up data.
@MainActor
final class OasisUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws { continueAfterFailure = false }

    private func demo(_ screen: String) {
        app.launchArguments = ["-demo", "YES", "-show", screen]
        app.launch()
    }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "There is no \(name).", file: file, line: line)
        button.tap()
    }

    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let match = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 5), "“\(text)” isn't on the screen.", file: file, line: line)
    }

    func testFinishesACheckIn() {
        demo("midday")
        tap("Begin, 7 minutes")
        see("Slow breaths for 1 minute")
        tap("Next")
        see("What happens when you stop")
        tap("Next")
        tap("Start")
        tap("Pause")
        tap("Resume")
        tap("Next")
        let words = app.textViews["What are you thankful for?"]
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("The first warm day")
        tap("Finish")
        see("Your palm has grown")
        see("Next is evening")
        tap("Back to your oasis")
        see("Begin, 3 minutes")
        tap("Journal")
        see("Thankful for")
        see("The first warm day")
    }

    func testLeavesACheckInEarly() {
        demo("midday")
        tap("Begin, 7 minutes")
        tap("Leave")
        see("Begin, 7 minutes")
    }

    func testChangesACheckIn() {
        demo("midday")
        tap("Change this check-in")
        tap("Remove Breathe")
        tap("Add Prayer")
        tap("Move Prayer up")
        app.buttons["Silence lasts 3 minutes"].tap()
        tap("Longer")
        see("Silence lasts 4 minutes")
        tap("15 minutes later")
        tap("Done")
        see("Begin, 9 minutes")
        see("Scripture, silence, prayer, gratitude")
    }

    func testMarksAndSavesAVerse() {
        demo("bible")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Verse 4.'")).firstMatch.tap()
        tap("Growth")
        tap("Save")
        see("Saved")
        tap("Close verse actions")
        tap("Kept verses")
        see("Even though I walk")
    }

    func testFindsAPlaceInTheBible() {
        demo("bible")
        tap("Search the Bible")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("John 3:16")
        see("For God so loved the world")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'For God so loved'")).firstMatch.tap()
        see("John 3")
    }

    func testLearnsAVerse() {
        demo("learn")
        app.buttons["Hidden word"].firstMatch.tap()
        tap("Hide more words")
        tap("Hide more words")
        see("The whole verse, from memory.")
        tap("Finish")
        see("Practices")
    }

    /// Writes a real file, in a folder of its own.
    func testKeepsTheJournalAfterARestart() {
        app.launchArguments = ["-library", "test-\(UUID().uuidString)"]
        app.launch()
        tap("Journal")
        tap("Write")
        let words = app.textViews["Your entry"]
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("The walk home")
        tap("Done")
        see("The walk home")
        app.terminate()
        app.launch()
        tap("Journal")
        see("The walk home")
    }

    /// Checks labels, sizes of buttons and contrast on each main screen.
    func testIsAccessible() throws {
        // One run lists everything that it finds.
        continueAfterFailure = true
        for screen in ["midday", "night", "edit", "breathe", "silence", "learn", "practices", "bible", "journal", "settings"] {
            demo(screen)
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 5))
            try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait, .contrast]) { issue in
                XCTContext.runActivity(named: "\(screen): \(issue.compactDescription) \(issue.element?.label ?? "")") { _ in }
                return false
            }
        }
    }
}
