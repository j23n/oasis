import Foundation
import OasisCore

/// Where the watch keeps its library, which holds the pauses and nothing that was said. The app and
/// its widgets share the folder, so the names to pray for are kept elsewhere.
nonisolated enum WatchFolder {
    static var url: URL {
        let group = Bundle.main.object(forInfoDictionaryKey: "OasisGroup") as? String
        return group.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
            ?? .applicationSupportDirectory
    }

    /// The widgets also read it while the watch is locked.
    static var file: LibraryFile { LibraryFile(folder: url, isProtected: false) }
    /// A library that holds only the people to pray for.
    static var people: LibraryFile { LibraryFile(folder: .applicationSupportDirectory.appending(path: "People")) }
}
