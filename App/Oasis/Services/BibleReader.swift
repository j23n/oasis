import OasisCore
import Observation

/// Reads the Bible's files away from the main actor and keeps the open book.
@Observable
final class BibleReader {
    private(set) var book: Book?
    private(set) var chapters: [Chapter] = []
    @ObservationIgnored private var search: Task<BibleSearch, Never>?

    func open(_ id: String) async {
        guard book?.id != id, let next = Bible.book(id) else { return }
        let read = await Task.detached { Bible.chapters(of: id) }.value
        guard !Task.isCancelled else { return }
        chapters = read
        book = next
    }

    func find(_ query: String) async -> [BibleSearch.Hit] {
        let search = search ?? Task.detached { BibleSearch() }
        self.search = search
        let all = await search.value
        return await Task.detached { all.find(query) }.value
    }
}
