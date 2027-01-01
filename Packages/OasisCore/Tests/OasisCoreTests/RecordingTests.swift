import Foundation
import Testing
@testable import OasisCore

@Suite struct RecordingTests {
    private func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }

    @Test func anEntryCanBeOnlySpoken() throws {
        var library = Library()
        let recording = Recording(file: "a.m4a", seconds: 65)
        library.save(Entry(kind: .gratitude, title: Entry.thanks, text: "", date: now, recording: recording))
        #expect(library.entries.count == 1)
        #expect(library.recordings == ["a.m4a"])
        #expect(recording.length == "1:05")
        let again = try Library.decode(library.encoded())
        #expect(again.entries.first?.recording == recording)
        #expect(again.entries.first?.kind == .gratitude)
        #expect(library.markdown { _ in "Today" }.contains("(A voice recording, 1:05)"))
        library.delete(library.entries[0])
        #expect(library.recordings.isEmpty)
    }

    @Test func aDraftKeepsItsRecording() {
        var library = Library()
        library.draft = Entry(kind: .gratitude, title: "", text: "", date: now, recording: Recording(file: "a.m4a", seconds: 3))
        #expect(library.recordings == ["a.m4a"])
        let finished = library.finishDraft(at: now)
        #expect(finished)
        #expect(library.entries.first?.recording?.seconds == 3)
        #expect(library.entries.first?.kind == .gratitude)
    }

    @Test func knowsGratitudeOfEarlierVersions() throws {
        func kind(_ fields: String) throws -> Entry.Kind {
            let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Tea","date":0,\#(fields)}"#
            return try JSONDecoder().decode(Entry.self, from: Data(json.utf8)).kind
        }
        #expect(try kind(#""title":"Thankful for""#) == .gratitude)
        #expect(try kind(#""title":"Tea""#) == .journal)
        #expect(try kind(#""title":"Thankful for","kind":"journal""#) == .journal)
        #expect(try kind(#""title":"Tea","kind":"song""#) == .journal)
    }

    @Test func writesTheWordsOutOnce() throws {
        var library = Library()
        let first = Recording(file: "a.m4a", seconds: 3), second = Recording(file: "b.m4a", seconds: 3)
        library.save(Entry(title: "Tea", text: "With Ruth. ", date: now, recording: first))
        library.draft = Entry(title: "", text: "", date: now, recording: second)
        #expect(library.unwritten == [second, first])
        library.writeOut(" She laughed.\n", of: first)
        library.writeOut("", of: second)
        #expect(library.entries[0].text == "With Ruth.\n\nShe laughed.")
        #expect(library.draft?.text == "")
        #expect(library.unwritten.isEmpty)
        library.writeOut("Again", of: first)
        #expect(library.entries[0].text == "With Ruth.\n\nShe laughed.")
        #expect(try Library.decode(library.encoded()).unwritten.isEmpty)
    }

    @Test func aRecordingWithoutTheMarkIsNotWrittenOut() throws {
        let recording = try JSONDecoder().decode(Recording.self, from: Data(#"{"file":"a.m4a","seconds":3}"#.utf8))
        #expect(recording == Recording(file: "a.m4a", seconds: 3))
    }

    @Test func keepsAndRemovesSoundFiles() throws {
        let folder = folder(), sound = folder.appending(path: "new.m4a")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("sound".utf8).write(to: sound)
        let recordings = RecordingFolder(folder: folder), recording = Recording(file: "a.m4a", seconds: 1)
        try recordings.adopt(sound, as: recording)
        #expect(recordings.exists(recording))
        #expect(!FileManager.default.fileExists(atPath: sound.path))
        #expect(recordings.url(of: Recording(file: "../../a.m4a", seconds: 1)) == recordings.url(of: recording))
        recordings.remove(["a.m4a"])
        #expect(!recordings.exists(recording))
    }
}
