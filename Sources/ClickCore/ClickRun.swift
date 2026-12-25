import CoreGraphics
import Foundation

public enum MissReason: Equatable, Sendable { case tooLate, screenLocked, noPermission, offScreen, appNotThere }

public enum Outcome: Equatable, Sendable {
    case clicked(Date)
    case missed(MissReason)
}

/// The state of one started schedule. Holds no timers, so it can be tested with made-up times.
public struct ClickRun: Sendable {
    /// A click later than this (the Mac was asleep, say) is skipped: by then
    /// something else may be under that spot.
    public static let grace: TimeInterval = 5

    private let steps: [ClickStep]
    public private(set) var outcomes: [UUID: Outcome] = [:]

    /// Fails unless there is at least one step and every step is ready.
    public init?(steps: [ClickStep], now: Date) {
        guard !steps.isEmpty, steps.allSatisfy({ $0.problem(now: now) == nil }) else { return nil }
        self.steps = steps.enumerated()
            .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
            .map(\.element)
    }

    public var next: ClickStep? { steps.first { outcomes[$0.id] == nil } }
    public var isFinished: Bool { next == nil }

    /// Clicks everything due at `now`. `click` returns why it could not click, or nil on success.
    public mutating func fireDue(now: Date, click: (CGPoint) -> MissReason?) {
        while let step = next, let point = step.point, step.date <= now {
            if now.timeIntervalSince(step.date) > Self.grace {
                outcomes[step.id] = .missed(.tooLate)
            } else if let reason = click(point) {
                outcomes[step.id] = .missed(reason)
            } else {
                outcomes[step.id] = .clicked(now)
            }
        }
    }
}
