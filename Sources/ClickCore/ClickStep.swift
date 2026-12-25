import CoreGraphics
import Foundation

/// One click the user has set up: where, and when.
public struct ClickStep: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    /// Global screen position, measured from the top-left of the main display.
    public var point: CGPoint?
    public var date: Date

    public init(id: UUID = UUID(), point: CGPoint? = nil, date: Date) {
        self.id = id
        self.point = point
        self.date = date
    }

    public enum Problem: Equatable, Sendable { case noSpot, timePassed }

    public func problem(now: Date) -> Problem? {
        if point == nil { return .noSpot }
        return date <= now ? .timePassed : nil
    }

    /// A new step to add after `steps`: two seconds after the latest one, or
    /// five minutes from now when there is nothing upcoming to follow.
    public static func following(_ steps: [ClickStep], now: Date) -> ClickStep {
        if let latest = steps.map(\.date).max(), latest > now {
            return ClickStep(date: latest + 2)
        }
        return ClickStep(date: now.wholeSecond + 300)
    }
}

extension Date {
    /// The picker shows whole seconds, so stored times must not hide a fraction.
    public var wholeSecond: Date {
        Date(timeIntervalSinceReferenceDate: timeIntervalSinceReferenceDate.rounded(.down))
    }
}

/// Rounds up, so the text only reads 0:00 once the click is actually due.
public func countdownText(_ interval: TimeInterval) -> String {
    let total = Int(max(0, interval).rounded(.up))
    let (days, hours, minutes, seconds) = (total / 86_400, total / 3_600 % 24, total / 60 % 60, total % 60)
    if days > 0 { return String(format: "%dd %d:%02d:%02d", days, hours, minutes, seconds) }
    if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, seconds) }
    return String(format: "%d:%02d", minutes, seconds)
}
