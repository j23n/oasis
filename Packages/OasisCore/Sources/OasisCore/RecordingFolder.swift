import Foundation

/// The sound files of the journal, beside library.json. An entry only holds the name of its file.
public struct RecordingFolder: Sendable {
    public let url: URL

    /// `folder` is the one with library.json.
    public init(folder: URL) { url = folder.appending(path: "Recordings") }

    /// Only the last part of a name counts, so that it can't lead out of the folder.
    public func url(of recording: Recording) -> URL { url(of: recording.file) }

    private func url(of file: String) -> URL { url.appending(path: (file as NSString).lastPathComponent) }

    public func exists(_ recording: Recording) -> Bool { FileManager.default.fileExists(atPath: url(of: recording).path) }

    /// Moves a finished file in, and protects it like the library.
    public func adopt(_ source: URL, as recording: Recording) throws {
        let files = FileManager.default, target = url(of: recording)
        try files.createDirectory(at: url, withIntermediateDirectories: true)
        if files.fileExists(atPath: target.path) { try files.removeItem(at: target) }
        try files.moveItem(at: source, to: target)
        #if os(iOS)
        try files.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: target.path)
        #endif
    }

    /// Deletes the files of entries that are gone.
    public func remove(_ names: Set<String>) {
        for name in names { try? FileManager.default.removeItem(at: url(of: name)) }
    }
}
