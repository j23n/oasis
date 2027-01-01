import Foundation
import OasisCore
import WatchConnectivity
import os

/// Tells the watch about the pauses, and takes in what was finished there. That can arrive while the
/// iPhone is locked and the library can't be read, so it waits in a folder of its own until then.
final class WatchLink: NSObject, WCSessionDelegate {
    private static let received = "watch.received"

    /// Called after something from the watch is in the library.
    var didMerge: () -> Void = {}
    private let store: OasisStore
    private let health: HealthLog
    private let settings: UserDefaults
    private let session: WCSession?
    private var sent: WatchSnapshot?
    private nonisolated let inbox: HandoverFolder
    private nonisolated let log = Logger(subsystem: "com.j23n.oasis", category: "watch")

    init(store: OasisStore, health: HealthLog, settings: UserDefaults, folder: URL) {
        self.store = store
        self.health = health
        self.settings = settings
        session = WCSession.isSupported() ? .default : nil
        inbox = HandoverFolder(url: folder.appending(path: "From the watch"))
        super.init()
    }

    /// iOS also starts the app in the background to hand something over, so this comes first.
    func start() {
        store.didSave = { [weak self] in self?.send() }
        session?.delegate = self
        session?.activate()
    }

    /// What the watch has to know, if that changed.
    func send() {
        guard let session, session.activationState == .activated, session.isWatchAppInstalled, store.problem == nil else { return }
        let snapshot = WatchSnapshot(
            store.library, savesMinutes: health.isSaving(.minutes), savesMoods: health.isSaving(.moods), received: received)
        guard snapshot != sent else { return }
        do {
            try session.updateApplicationContext([WatchKey.snapshot: JSONEncoder().encode(snapshot)])
            sent = snapshot
        } catch {
            log.error("The watch can't be told.")
        }
    }

    /// The latest handovers that are in the library. One that comes again is left out.
    private var received: [UUID] {
        get { (settings.stringArray(forKey: Self.received) ?? []).compactMap(UUID.init) }
        set { settings.set(newValue.suffix(100).map(\.uuidString), forKey: Self.received) }
    }

    /// Adds what has arrived to the library. Each part stays in its folder until the library is saved.
    func merge() {
        guard store.problem == nil else { return }
        let arrived = inbox.all()
        guard !arrived.isEmpty else { return }
        var known = received
        for handover in arrived where !known.contains(handover.id) {
            if let recording = handover.entry?.recording, let sound = inbox.sound(of: handover) {
                do {
                    try store.recordings?.adopt(sound, as: recording)
                } catch {
                    log.error("A recording from the watch can't be kept yet.")
                    continue
                }
            }
            store.change { $0.take(handover) }
            known.append(handover.id)
        }
        store.saveNow()
        guard !store.isUnsaved else { return }
        received = known
        for handover in arrived where known.contains(handover.id) { inbox.remove(handover.id) }
        send()
        didMerge()
    }

    private nonisolated func keep(_ data: Any?, sound: URL? = nil) {
        do {
            guard let data = data as? Data else { return }
            try inbox.add(JSONDecoder().decode(Handover.self, from: data), sound: sound)
        } catch {
            log.error("Something from the watch can't be kept.")
        }
        Task { @MainActor in merge() }
    }

    // MARK: The session, which calls from a background thread

    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?
    ) {
        Task { @MainActor in
            merge()
            send()
        }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            sent = nil
            send()
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Another watch is worn now.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        keep(userInfo[WatchKey.handover])
    }

    /// The system deletes the file as soon as this returns.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        keep(file.metadata?[WatchKey.handover], sound: file.fileURL)
    }
}
