import Foundation
import OasisCore

/// Where the watch keeps its library, which holds the pauses and nothing that was said. The app and
/// its widgets share the folder.
nonisolated enum WatchFolder {
    static var url: URL {
        let group = Bundle.main.object(forInfoDictionaryKey: "OasisGroup") as? String
        return group.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
            ?? .applicationSupportDirectory
    }

    static var file: LibraryFile { LibraryFile(folder: url) }
}
