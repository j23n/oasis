import Foundation
import Testing
@testable import OasisCore

@Suite struct QuietTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func joinsStepsThatFollowEachOther() {
        var quiet = QuietTime()
        quiet.start(at: at(0))
        quiet.stop(at: at(60))
        quiet.start(at: at(60))
        quiet.stop(at: at(180))
        #expect(quiet.toSave == DateInterval(start: at(0), end: at(180)))
    }

    @Test func savesOneEntryWithoutTheBreaks() {
        var quiet = QuietTime()
        quiet.start(at: at(0))
        quiet.stop(at: at(60))
        quiet.stop(at: at(200))
        quiet.start(at: at(300))
        quiet.stop(at: at(360))
        #expect(quiet.toSave == DateInterval(start: at(0), end: at(120)))
        #expect(!quiet.isCounting)
    }

    @Test func dropsAGlanceAndCapsAForgottenApp() {
        var glance = QuietTime()
        glance.start(at: at(0))
        glance.stop(at: at(12))
        #expect(glance.toSave == nil)
        var forgotten = QuietTime()
        forgotten.start(at: at(0))
        forgotten.stop(at: at(9000))
        #expect(forgotten.toSave?.duration == 1800)
    }

    @Test func survivesAClockThatGoesBack() {
        var quiet = QuietTime()
        quiet.start(at: at(100))
        quiet.stop(at: at(40))
        #expect(quiet.toSave == nil)
    }
}

@Suite struct SessionLengthTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func changesASilenceBeforeItStarts() {
        var session = Session(practice: .silence, now: now)
        session.change(longer: true, at: now)
        #expect(session.minutes == 4)
        #expect(session.clock.label(at: now) == "4:00")
        session.clock.start(at: now)
        #expect(!session.canChange(longer: true, at: now))
        session.change(longer: true, at: now)
        #expect(session.minutes == 4)
    }

    @Test func leavesTheOthersAlone() {
        let session = Session(practice: .breathe, now: now)
        #expect(!session.canChange(longer: true, at: now))
    }
}

@Suite struct LibraryFileTests {
    let file: LibraryFile
    init() { file = LibraryFile(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)) }

    private func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file.url)
    }

    @Test func startsNewAndComesBack() throws {
        var library = try file.load()
        #expect(library == Library())
        library.pray(for: "Ruth", on: today, in: calendar)
        try file.save(library)
        #expect(try file.load() == library)
    }

    @Test func saysWhyItCannotRead() throws {
        try write(#"{"version": 99}"#)
        #expect(throws: LibraryFile.Problem.tooNew) { try file.load() }
        try write("not json")
        #expect(throws: LibraryFile.Problem.damaged) { try file.load() }
    }

    @Test func keepsADamagedFile() throws {
        try write("not json")
        try file.setAside(at: Date(timeIntervalSince1970: 5))
        #expect(try file.load() == Library())
        let kept = file.url.deletingLastPathComponent().appending(path: "library-damaged-5.json")
        #expect(try String(contentsOf: kept, encoding: .utf8) == "not json")
    }
}

@Test func namesAnEntryWithoutATitle() {
    let date = Date(timeIntervalSince1970: 0)
    #expect(Entry(title: " ", text: "The walk home was cold and bright", date: date).name == "The walk home was cold and…")
    #expect(Entry(title: "", text: "", date: date).name == "New entry")
    #expect(Entry(title: "Tea", text: "x", date: date).name == "Tea")
}
