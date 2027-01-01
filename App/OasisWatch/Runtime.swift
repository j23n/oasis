import WatchKit
import os

/// Keeps the app awake while the wrist is down, for up to an hour. It ends when the person leaves the app.
final class Runtime: NSObject, WKExtendedRuntimeSessionDelegate {
    private var session: WKExtendedRuntimeSession?
    /// The person went to another app or to the watch face.
    var left: () -> Void = {}
    private let log = Logger(subsystem: "com.j23n.oasis", category: "runtime")

    var isRunning: Bool { session?.state == .running }

    func start() {
        guard session == nil else { return }
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        session.start()
        self.session = session
    }

    func stop() {
        session?.delegate = nil
        session?.invalidate()
        session = nil
    }

    private func ended(_ reason: WKExtendedRuntimeSessionInvalidationReason) {
        session = nil
        log.info("The session ended, reason \(reason.rawValue, privacy: .public).")
        if reason == .resignedFrontmost { left() }
    }

    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: (any Error)?
    ) {
        Task { @MainActor in ended(reason) }
    }
}
