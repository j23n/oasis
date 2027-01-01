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

    /// For a button that the sheet underneath has as well.
    private func tapOnTop(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(button, "There is no \(name) to tap.", file: file, line: line)
        button?.tap()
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
        see("I have told you these things")
        tap("Next")
        XCTAssertFalse(app.buttons["Next"].exists, "Silence waits for Start.")
        tap("Start")
        tap("Next")
        let words = app.textViews["Your entry"]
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

    /// Breath takes a minute, and then waits for Next.
    func testWaitsAfterATimerEnds() {
        demo("breathe-silence")
        tap("Begin, 2 minutes")
        see("Breathe in")
        let ended = NSPredicate(format: "label == 'Tap Next when you are ready. Silence follows.'")
        XCTAssertTrue(app.descendants(matching: .any).matching(ended).firstMatch.waitForExistence(timeout: 75))
        see("Rest a moment")
        see("Step 1 of 2, Breathwork")
        tap("Next")
        see("Step 2 of 2, Silence")
        XCTAssertTrue(app.buttons["Start"].exists, "Silence waits for Start.")
    }

    /// At 0:40 it is still the day before, and its last pause waits.
    func testFinishesTheDayAfterMidnight() {
        demo("after-midnight")
        see("Wednesday, May 13")
        tap("Begin, 5 minutes")
        tap("Next")
        see("What are you thankful for?")
        tap("Next")
        tap("Start")
        tap("Finish")
        see("Your cedar has grown")
        see("That was the last pause today")
        tap("Back to your oasis")
        see("Again, 5 minutes")
    }

    func testLeavesAPauseEarly() {
        demo("midday")
        tap("Begin, 7 minutes")
        tap("Leave this pause")
        see("Begin, 7 minutes")
    }

    /// The tab of each pause opens it, and a pause that is done says so.
    func testSwitchesBetweenPauses() {
        demo("midday")
        func tab(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ", ")).firstMatch
        }
        XCTAssertTrue(tab("Midday Pause").waitForExistence(timeout: 5))
        XCTAssertTrue(tab("Midday Pause").isSelected)
        tab("First Light").tap()
        see("Again, ")
        XCTAssertTrue(tab("First Light").isSelected)
        XCTAssertFalse(tab("Midday Pause").isSelected)
        XCTAssertEqual(tab("First Light").value as? String, "Done today")
        tab("Entrust").tap()
        tap("Begin, 5 minutes")
        see("Entrust")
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

    func testWritesInASessionJournal() {
        demo("journaling-day")
        see("From your day")
        app.buttons.matching(NSPredicate(format: "label CONTAINS '38 minute walk'")).firstMatch.tap()
        see("What did you notice on the way?")
        let words = app.textViews["Your entry"]
        words.tap()
        words.typeText("The river path was empty.")
        tap("Close the keyboard")
        tap("Mood")
        see("How do you feel right now?")
        tap("Done")
        tap("Finish")
        tap("Journal")
        tap("Entries")
        see("38 minute walk")
        see("Slightly pleasant")
        see("The river path was empty.")
    }

    /// The demo only pretends to listen, so no microphone is needed.
    func testSaysWhatItIsThankfulFor() {
        demo("journal")
        tap("Record a voice message")
        tap("Throw this recording away")
        tap("Gratitude")
        see("What are you thankful for?")
        tap("Record a voice message")
        sleep(2)
        tap("Stop and keep the recording")
        see("Play the recording")
        let words = app.textViews["Your entry"]
        let isWritten = expectation(for: NSPredicate(format: "value CONTAINS 'Ruth called'"), evaluatedWith: words)
        wait(for: [isWritten], timeout: 5)
        tap("Save")
        tap("Gratitude")
        XCTAssertFalse(app.staticTexts["Everyone at one table"].exists, "Only gratitude is shown.")
        tap("Listen")
        tap("Pause")
        see("Thankful for")
    }

    /// Gratitude in a pause is a page of the journal, and can be said too.
    func testSaysItInAPause() {
        demo("gratitude")
        tap("Record a voice message")
        sleep(2)
        tap("Stop and keep the recording")
        tap("Delete the recording")
        tap("Record a voice message")
        sleep(1)
        XCTAssertFalse(app.buttons["Finish"].exists, "The recording ends first.")
        tap("Stop and keep the recording")
        tap("Finish")
        tap("Journal")
        tap("Entries")
        XCTAssertTrue(app.buttons["Listen"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "Listen").count, 2, "The made-up one, and the new one.")
    }

    func testPraysForAFewPeople() {
        demo("prayer")
        see("Ruth. Say their name, and ask for a calm mind")
        see("Name 1 of 3")
        tap("Next name")
        see("Dad. Say their name, and ask for patience")
        tap("Something changed")
        see("How is Dad now?")
        tap("Not now")
        see("Dad. Say their name")
        tap("Next name")
        see("Our street. Say their name, and ask for one good thing")
        tap("Amen")
        see("Anyone else on your mind?")
        tap("Add someone")
        let name = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Name' AND elementType IN {49, 52}")).firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Jonas")
        tap("Just today")
        see("Jonas comes up in today’s pauses.")
        tap("Add")
        see("Jonas. Say their name")
        tap("Amen")
        tap("Finish")
        tap("Journal")
        tap("People")
        see("Jonas")
    }

    func testGivesThanksForAnAnsweredPrayer() {
        demo("prayer-change")
        see("How is Ruth now?")
        tap("It was answered, Give thanks, and keep it if you like")
        see("Thank God for it")
        let words = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == 'What happened' AND elementType IN {49, 52}")).firstMatch
        words.tap()
        words.typeText("She called from the train.")
        tap("Amen")
        see("Dad. Say their name")
        tap("Leave this pause")
        tap("Journal")
        tap("Entries")
        see("Thankful for Ruth")
        tap("People")
        tap("Ruth")
        see("She called from the train.")
        tap("Pray for Ruth again")
        tap("Keep praying")
        see("You ask for")
    }

    func testBookmarksAndLearnsAVerse() {
        demo("bible")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Verse 4.'")).firstMatch.tap()
        tap("Bookmark")
        tap("Growth")
        let learns = app.switches.firstMatch
        XCTAssertTrue(learns.waitForExistence(timeout: 5))
        learns.switches.firstMatch.tap()
        see("Next practice: today")
        tap("Close verse actions")
        tap("Bookmarks")
        see("Learning 3")
        tap("Learn Romans 8:38 by heart")
        see("Learning 4")
        tap("Practice Psalm 23:4, next today")
        see("Hide the words, keep the Word.")
        see("Learn another bookmark")
    }

    func testReadsAPlanInAPause() {
        demo("midday")
        tap("Change this pause")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'What Scripture reads'")).firstMatch.tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'A reading plan'")).firstMatch.tap()
        see("There are no dates")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark'")).firstMatch.tap()
        see("Next is Mark 1:1")
        tapOnTop("Done")
        see("Your plan, Mark")
        tapOnTop("Done")
        see("Verse for today")
        see("Next in Mark, 1:1")
        tap("Begin, 7 minutes")
        tap("Next")
        see("Mark 1:1")
        see("Next time, Mark 1:")
        tap("Next")
        tap("Start")
        tap("Next")
        tap("Finish")
        see("Next in Mark, whenever you like")
    }

    func testStartsAPlanInTheListOfBooks() {
        demo("books")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Start a reading plan'")).firstMatch.tap()
        see("There are no dates")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark'")).firstMatch.tap()
        see("Reading Mark")
        let midday = app.switches.matching(NSPredicate(format: "label CONTAINS 'Midday Pause'")).firstMatch
        XCTAssertTrue(midday.waitForExistence(timeout: 5))
        XCTAssertEqual(midday.value as? String, "0", "No pause reads a plan before someone says so.")
        midday.switches.firstMatch.tap()
        tap("Close")
        tap("Today")
        see("Next in Mark, 1:1")
        tap("Begin, 7 minutes")
        tap("Next")
        see("Next time, Mark 1:")
    }

    func testStartsAndStopsAPlanOnToday() {
        demo("midday")
        see("Verse for today")
        tap("Reading plan")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Philippians'")).firstMatch.tap()
        see("Reading Philippians")
        tap("No plan for now")
        see("Verse for today")
    }

    func testGoesOnFromAnotherChapter() {
        demo("plan-page")
        see("Next, Mark 4:1–20")
        tap("Mark 9")
        see("Next, Mark 9:1")
        tapOnTop("Read now, 3 minutes")
        see("Next time, Mark 9:")
        tap("Finish")
        see("Next in Mark, 9:")
        tap("Bible")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Psalm 23'")).firstMatch.tap()
        see("Next in your plan, Mark 9:")
    }

    func testFinishesAPlan() {
        demo("plan-last")
        see("This is the end of Mark")
        tap("Finish")
        see("You have read Mark")
        tap("Go on with Luke")
        see("Reading Luke")
        see("Next, Luke 1:1")
    }

    func testReadsTheLastPartAgain() {
        demo("plan-return")
        see("Last time, in Mark 3:20–35")
        tap("Read that first")
        see("Mark 4:1–20")
        XCTAssertFalse(app.buttons["Read that first"].exists)
    }

    func testOpensTheBooksAtTheCurrentOne() {
        demo("books")
        let psalms = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Psalms'")).firstMatch
        XCTAssertTrue(psalms.waitForExistence(timeout: 5))
        XCTAssertTrue(psalms.isHittable, "The list opens at the current book.")
        psalms.tap()
        see("You’re in Psalm 23.")
        tap("Books")
        tap("New Testament")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'John'")).firstMatch.tap()
        tap("John 3")
        see("Jesus and Nicodemus")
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
        tap("Hints")
        app.buttons["Hidden word"].firstMatch.tap()
        tap("Almost")
        tap("Recall")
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

    /// Contrast findings that are wrong, by screen and label. Each was measured in the pixels of the
    /// audit's own picture of the element: text on background, and their ratio. At least 4.5 is needed.
    private static let goodContrast: [String: Set<String>] = [
        // The card with the verse ends behind the tab bar, so the audit sees the bar. Scrolled up, F8F4EC on 4D6046,
        // the lightest part of the card: 6.2, and D5DDCC on 3A4B36: 6.7
        "midday": [
            "I have told you these things so that in Me you may have peace. In the world you will have tribulation. But take courage; I have overcome the world!",
            "John 16:33",
        ],
        // Under Any time, behind the tab bar. Scrolled up, 41625F on FFFFFF: 6.7, and 75561F on FFFFFF: 6.8
        "night": ["Breathwork", "Scripture"],
        // 29271F on F6F2E9: 13.4. iOS puts a narrow space before PM.
        "finished": ["Next is Examen, at 6:00\u{202F}PM. If you miss it, nothing wilts."],
        // 2E3D2B on FFFFFF: 11.5
        "journal": ["Write"],
        "journal-day": ["Write"],
        "journal-thanks": ["Write"],
        "recorded": ["Write"],
        // 2E3D2B on E0E0D3: 8.7. The last card is partly behind the tab bar, so the audit sees the bar.
        // Scrolled up, 2E3D2B on FFFFFF: 11.5, and 29271F on FFFFFF: 15.0
        "entries": ["Write", "What do you want to carry into tomorrow?", "Less than I packed. The people, mostly."],
        "people": ["Write"],
        // F8F4EC on 4D5E48: 6.4
        "prayer": ["Something changed"],
        // 2E3D2B on DAD7C6: 8.0
        "prayer-change": ["Not now"],
        // 5D5745 on DCDCCD: 5.2 while it can't be tapped, 2E3D2B on F7F3EB: 10.4, and 2E3D2B on FFFFFF: 11.6.
        // The explanation is behind Add while the keyboard is open. Scrolled up, 5D5745 on EFE7DB: 5.9
        "prayer-add": [
            "Add", "Who is on your mind?", "Always",
            "After four weeks, Oasis asks once how it is going. If you don’t answer, it comes to rest.",
        ],
        // 5D5745 on F0EADD: 6.0
        "mood": ["Also saved to Apple Health."],
        // The same, and 5D5745 on F4EFE5: 6.3
        "mood-words": ["Also saved to Apple Health.", "Choose as many as you like."],
        // Behind Done, so the audit sees the page's end. Scrolled up, 29271F on FFFFFF: 15.0, and 5D5745 on FFFFFF: 7.2
        "edit": ["Read to me", "A voice says each step"],
        // Scrolled out at the top, so the audit sees what is above the list, or cut off at the bottom. In the list,
        // 29271F on F5F1E7: 13.3 at its top, and on EFE8DA: 12.3 at its end. 2E3D2B on DEDFD1: 8.6 for New Testament
        "books": ["New Testament", "Ruth", "1 Samuel", "2 Samuel", "1 Kings", "2 Kings", "1 Chronicles", "Lamentations"],
        "plan-books": ["New Testament", "Ruth", "1 Samuel", "2 Samuel", "1 Kings", "2 Kings", "1 Chronicles", "Lamentations"],
        // Cut off at the bottom. Scrolled up, 2E3D2B on FFFFFF: 11.6
        "plan-page": ["The Demons and the Pigs"],
        // 5D5745 on F6F2E9: 6.4
        "chapters": ["150 psalms. You’re in Psalm 23."],
        // The white card with the verse ends behind the tab bar. Scrolled up, 2E3D2B on FFFFFF: 11.6, and
        // 5D5745 on FFFFFF: 7.2
        "plan": [
            "I have told you these things so that in Me you may have peace. In the world you will have tribulation. But take courage; I have overcome the world!",
            "John 16:33",
        ],
        // 29271F on F6F2E9: 13.4
        "plan-choose": ["There are no dates, so you can’t fall behind. Your place is kept if you switch."],
        // 29271F on FFFFFF: 15.0
        "verse": ["Joy", "Peace", "Growth", "Love"],
        // 29271F on F5F1E8: 13.3 at the top of the list, and on F1ECE0: 12.7 at its end
        "bookmarks": [
            "“Be still and know that I am God; I will be exalted among the nations, I will be exalted over the earth.”",
            "The LORD is my shepherd; I shall not want.",
            "He restores my soul; He guides me in the paths of righteousness for the sake of His name.",
            "Surely goodness and mercy will follow me all the days of my life, and I will dwell in the house of the LORD forever.",
            "For I am convinced that neither death nor life, neither angels nor principalities, neither the present nor the future, nor any powers,",
        ],
        // 5D5745 on F7F3EA: 6.5, and 2E3D2B on DCDBCB: 8.3 for the other three
        "memorize": ["Hide the words, keep the Word.", "Hints", "Almost", "Recall"],
        // 2E3D2B on F7F3EB: 10.4, and 29271F on F6F2E9: 13.4
        "health": [
            "Your day, for your journal",
            "Oasis looks at today only when you open the journal, and keeps only what you add to an entry. Everything stays on this iPhone.",
        ],
        // 29271F on F2EDE1: 12.8
        "welcome": ["A quiet place in your day. Four gentle pauses, rooted in scripture, prayer and stillness."],
    ]

    /// Checks labels, sizes of buttons and contrast on each main screen.
    func testIsAccessible() throws {
        // One run lists everything that it finds.
        continueAfterFailure = true
        let screens = [
            "midday", "night", "edit", "breathe", "silence", "scripture", "prayer", "prayer-change", "prayer-thanks", "finished", "journal", "journal-day",
            "journal-thanks", "recorded", "entries", "entry-voice", "people", "person", "prayer-add",
            "mood", "mood-words", "bible", "verse", "bookmarks", "memorize", "settings", "health", "welcome",
            "books", "chapters", "plan", "plan-read", "plan-page", "plan-choose", "plan-finished", "plan-books", "source",
        ]
        for screen in screens {
            demo(screen)
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 5))
            try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait, .contrast]) { issue in
                let label = issue.element?.label ?? ""
                // The empty suggestions over iOS's own keyboard.
                if issue.auditType == .sufficientElementDescription, issue.detailedDescription.contains("TUIPredictionViewCell") { return true }
                if issue.auditType == .contrast, Self.goodContrast[screen]?.contains(label) == true { return true }
                XCTContext.runActivity(named: "\(screen): \(issue.compactDescription) \(label)") { _ in }
                return false
            }
        }
    }
}
