import Foundation
import OasisCore
import Observation
import WatchConnectivity
import os

/// Hands what was finished on the watch to the iPhone, and hears about the pauses from there. A
/// handover stays here until the iPhone says that it is safe, however long the iPhone is away.
@Observable
final class PhoneLink: NSObject, WCSessionDelegate {
    private static let sentKey = "phone.sent", savesMinutes = "savesMindfulMinutes", savesMoods = "savesMoods"

    /// What the iPhone doesn't have yet.
    private(set) var waiting: [Handover]

    @ObservationIgnored private let store: OasisStore
    @ObservationIgnored private let people: OasisStore
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private let outbox: HandoverFolder?
    @ObservationIgnored private let session: WCSession?
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "phone")

    /// Without a folder nothing is kept or sent, for made-up data.
    init(store: OasisStore, people: OasisStore, settings: UserDefaults, folder: URL?) {
        self.store = store
        self.people = people
        self.settings = settings
        outbox = folder.map { HandoverFolder(url: $0.appending(path: "For the iPhone")) }
        waiting = outbox?.all() ?? []
        session = folder != nil && WCSession.isSupported() ? .default : nil
        super.init()
    }

    func start() {
        session?.delegate = self
        session?.activate()
    }

    /// What the person chose on the iPhone.
    var isSavingMinutes: Bool { settings.bool(forKey: Self.savesMinutes) }
    var isSavingMoods: Bool { settings.bool(forKey: Self.savesMoods) }

    /// Keeps something for the iPhone, and sends it when that is possible.
    func handOver(visit: Visit? = nil, entry: OasisCore.Entry? = nil, prayer: PrayerChange? = nil, sound: URL? = nil) {
        let handover = Handover(date: store.now, visit: visit, entry: entry, prayer: prayer)
        do {
            try outbox?.add(handover, sound: sound)
            waiting.append(handover)
            send()
        } catch {
            log.error("Something for the iPhone can't be kept.")
        }
    }

    /// The system goes on with this when the app is closed. What the iPhone hasn't confirmed after a day goes again.
    private func send() {
        guard let session, let outbox, session.activationState == .activated else { return }
        let onTheWay = Set(
            session.outstandingUserInfoTransfers.compactMap { $0.userInfo[WatchKey.id] as? String }
                + session.outstandingFileTransfers.compactMap { $0.file.metadata?[WatchKey.id] as? String })
        var sent = sent
        for handover in waiting {
            let id = handover.id.uuidString
            guard !onTheWay.contains(id), sent[id].map({ store.now.timeIntervalSince($0) > 24 * 3600 }) ?? true,
                  let data = try? JSONEncoder().encode(handover) else { continue }
            let content: [String: Any] = [WatchKey.id: id, WatchKey.handover: data]
            if let sound = outbox.sound(of: handover) {
                session.transferFile(sound, metadata: content)
            } else {
                session.transferUserInfo(content)
            }
            sent[id] = store.now
        }
        self.sent = sent
    }

    /// When each handover went out.
    private var sent: [String: Date] {
        get { settings.dictionary(forKey: Self.sentKey) as? [String: Date] ?? [:] }
        set { settings.set(newValue, forKey: Self.sentKey) }
    }

    private func follow(_ data: Data) {
        guard let snapshot = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else {
            return log.error("The iPhone's news can't be read.")
        }
        let safe = Set(snapshot.received)
        for handover in waiting where safe.contains(handover.id) { outbox?.remove(handover.id) }
        waiting.removeAll { safe.contains($0.id) }
        let ids = Set(waiting.map(\.id.uuidString))
        sent = sent.filter { ids.contains($0.key) }
        settings.set(snapshot.savesMinutes, forKey: Self.savesMinutes)
        settings.set(snapshot.savesMoods, forKey: Self.savesMoods)
        store.change { $0.follow(snapshot, waiting: waiting) }
        store.saveNow()
        guard people.problem == nil else { return }
        people.change { $0.followPrayers(snapshot, waiting: waiting) }
        people.saveNow()
    }

    /// Hears the latest news once more, for what couldn't be kept while the watch was locked.
    func followAgain() {
        if let news = session?.receivedApplicationContext[WatchKey.snapshot] as? Data { follow(news) }
    }

    // MARK: The session, which calls from a background thread

    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?
    ) {
        let news = session.receivedApplicationContext[WatchKey.snapshot] as? Data
        Task { @MainActor in
            if let news { follow(news) }
            send()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let news = applicationContext[WatchKey.snapshot] as? Data else { return }
        Task { @MainActor in follow(news) }
    }

    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: (any Error)?) {
        guard error != nil else { return }
        retry(userInfoTransfer.userInfo[WatchKey.id] as? String)
    }

    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?) {
        guard error != nil else { return }
        retry(fileTransfer.file.metadata?[WatchKey.id] as? String)
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        Task { @MainActor in send() }
    }

    /// Lets it go again the next time, and not at once, because it may fail for the same reason.
    private nonisolated func retry(_ id: String?) {
        guard let id else { return }
        Task { @MainActor in sent[id] = nil }
    }
}
