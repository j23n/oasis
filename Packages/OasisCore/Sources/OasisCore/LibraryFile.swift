import Foundation

/// The file that holds the library. It never writes over a file that it couldn't read.
public struct LibraryFile: Sendable {
    public enum Problem: Error, Equatable {
        /// A newer version of the app wrote it.
        case tooNew
        /// It isn't what the app wrote.
        case damaged
        /// It can't be opened right now, such as before the phone was unlocked.
        case closed
    }

    public let url: URL
    /// It can only be read while the device is unlocked.
    private let isProtected: Bool

    public init(folder: URL, isProtected: Bool = true) {
        url = folder.appending(path: "library.json")
        self.isProtected = isProtected
    }

    /// The library, or a new one when there is no file yet.
    public func load() throws(Problem) -> Library {
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        guard let data = try? Data(contentsOf: url) else { throw .closed }
        do {
            return try Library.decode(data)
        } catch is Library.TooNew {
            throw .tooNew
        } catch {
            throw .damaged
        }
    }

    public func save(_ library: Library) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var options: Data.WritingOptions = .atomic
        #if os(iOS) || os(watchOS)
        if isProtected { options.insert(.completeFileProtection) }
        #endif
        try library.encoded().write(to: url, options: options)
    }

    /// Keeps a damaged file under another name, so that the app can start with a new one.
    public func setAside(at now: Date) throws {
        let name = "library-damaged-\(Int(now.timeIntervalSince1970)).json"
        try FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appending(path: name))
    }
}
