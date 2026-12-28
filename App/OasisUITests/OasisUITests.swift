import XCTest

/// Taps through the app the way a person would. Most tests use made-up data.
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

    func testFinishesAPause() {
        demo("midday")
        tap("Begin, 7 minutes")
        see("Breathe in")
        tap("Vibrate with each breath")
        see("Breaths are still. Start and end vibrate.")
        tap("Pause")
        see("Paused")
        tap("Continue")
        tap("Next")
        see("What happens when you stop")
        tap("Next")
        XCTAssertFalse(app.buttons["Next"].exists, "Silence waits for Start.")
        tap("Start")
        tap("Next")
        let words = app.textViews["What are you thankful for?"]
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("The first warm day")
        tap("Finish")
        see("Your palm has grown")
        see("Next is Examen")
        tap("How are you now?, Only if you like")
        tap("Next")
        tap("Grateful")
        tap("Done")
        see("Tap to change")
        tap("Back to your oasis")
        see("Begin, 6 minutes")
        tap("Journal")
        tap("Entries")
        see("Thankful for")
        see("The first warm day")
    }

    /// Breath takes a minute, and then the next step comes by itself.
    func testMovesOnByItself() {
        demo("breathe-silence")
        tap("Begin, 2 minutes")
        see("Breathe in")
        let label = NSPredicate(format: "label BEGINSWITH 'Step 2 of 2, Silence'")
        XCTAssertTrue(app.descendants(matching: .any).matching(label).firstMatch.waitForExistence(timeout: 75))
        XCTAssertTrue(app.buttons["Pause"].exists, "Silence runs without a tap.")
    }

    func testLeavesAPauseEarly() {
        demo("midday")
        tap("Begin, 7 minutes")
        tap("Leave this pause")
        see("Begin, 7 minutes")
    }

    func testChangesAPause() {
        demo("midday")
        tap("Change this pause")
        tap("Remove Breathwork")
        tap("Add Prayer")
        tap("Move Prayer up")
        tap("Longer Silence")
        see("Silence lasts 4 minutes")
        tap("15 minutes later")
        tap("Done")
        see("Begin, 9 minutes")
        see("12:45")
    }

    func testWritesAboutTheDay() {
        demo("journal-day")
        app.buttons.matching(NSPredicate(format: "label CONTAINS '38 minute walk'")).firstMatch.tap()
        see("What did you notice on the way?")
        let words = app.textViews["Your entry"]
        words.tap()
        words.typeText("The river path was empty.")
        tap("Mood")
        see("How do you feel right now?")
        tap("Done")
        tap("Save")
        see("38 minute walk")
        see("Slightly pleasant")
        see("The river path was empty.")
    }

    func testMarksAndSavesAVerse() {
        demo("bible")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Verse 4.'")).firstMatch.tap()
        tap("Growth")
        tap("Close verse actions")
        tap("Save verse 4")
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
        demo("memorize")
        tap("Hide more words")
        app.buttons["Hidden word"].firstMatch.tap()
        tap("Hide more words")
        tap("Hide more words")
        see("The whole verse, from memory.")
        tap("I remembered it")
        see("Well remembered. It comes back tomorrow.")
    }

    func testWelcomesOnce() {
        app.launchArguments = ["-library", "test-\(UUID().uuidString)", "-welcomed", "NO"]
        app.launch()
        for _ in 0..<3 { tap("Continue") }
        tap("Step into Oasis")
        see("Peace to you")
    }

    /// Writes a real file, in a folder of its own.
    func testKeepsTheJournalAfterARestart() {
        app.launchArguments = ["-library", "test-\(UUID().uuidString)", "-welcomed", "YES"]
        app.launch()
        tap("Journal")
        let words = app.textViews["Your entry"]
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("The walk home")
        sleep(1)
        app.terminate()
        app.launch()
        tap("Journal")
        XCTAssertEqual(app.textViews["Your entry"].value as? String, "The walk home", "The draft is kept.")
        tap("Save")
        see("The walk home")
        app.terminate()
        app.launch()
        tap("Journal")
        tap("Entries")
        see("The walk home")
    }

    /// Checks labels, sizes of buttons and contrast on each main screen.
    func testIsAccessible() throws {
        // One run lists everything that it finds.
        continueAfterFailure = true
        let screens = [
            "midday", "night", "edit", "breathe", "silence", "scripture", "prayer", "finished", "journal", "journal-day", "entries",
            "mood", "mood-words", "bible", "memorize", "settings", "health", "welcome",
        ]
        for screen in screens {
            demo(screen)
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 5))
            try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait, .contrast]) { issue in
                XCTContext.runActivity(named: "\(screen): \(issue.compactDescription) \(issue.element?.label ?? "")") { _ in }
                return false
            }
        }
    }
}
