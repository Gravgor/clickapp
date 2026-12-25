import CoreGraphics
import Foundation

/// Runs a `ClickRun` against the real clock.
@MainActor
public final class ClickScheduler {
    /// How long before each click `prepare` is called. Leaves time for an app to come to the front.
    public static let lead: TimeInterval = 2

    public private(set) var run: ClickRun?
    private var timer: DispatchSourceTimer?
    private var preparedID: UUID?
    private let click: (CGPoint) -> MissReason?
    private let prepare: () -> Void
    private let changed: () -> Void

    public init(click: @escaping (CGPoint) -> MissReason?,
                prepare: @escaping () -> Void = {},
                changed: @escaping () -> Void = {}) {
        self.click = click
        self.prepare = prepare
        self.changed = changed
    }

    /// Returns false, and does nothing, if the steps are not all ready.
    public func start(_ steps: [ClickStep]) -> Bool {
        guard let run = ClickRun(steps: steps, now: Date()) else { return false }
        stop()
        self.run = run
        advance()
        return true
    }

    public func stop() {
        timer?.cancel()
        timer = nil
        preparedID = nil
        run = nil
    }

    private func advance() {
        timer?.cancel()
        timer = nil
        run?.fireDue(now: Date(), click: click)
        if let next = run?.next {
            if preparedID != next.id, next.date.timeIntervalSinceNow <= Self.lead {
                preparedID = next.id
                prepare()
            }
            wake(at: preparedID == next.id ? next.date : next.date - Self.lead)
        }
        changed()
    }

    private func wake(at date: Date) {
        // Strict: no power-saving delay. Wall clock: stays right across sleep and clock changes.
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        timer.schedule(wallDeadline: .now() + max(0, date.timeIntervalSinceNow), leeway: .nanoseconds(0))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.advance() }
        }
        self.timer = timer
        timer.resume()
    }
}
