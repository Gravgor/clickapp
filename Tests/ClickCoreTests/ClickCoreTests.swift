import CoreGraphics
import Foundation
import Testing
@testable import ClickCore

private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
private let a = CGPoint(x: 100, y: 200)
private let b = CGPoint(x: 900, y: 50)

private func step(_ point: CGPoint?, _ offset: TimeInterval) -> ClickStep {
    ClickStep(point: point, date: t0 + offset)
}

@Suite struct Setup {
    @Test func stepWithoutSpotIsNotReady() {
        #expect(step(nil, 10).problem(now: t0) == .noSpot)
    }

    @Test func stepInThePastIsNotReady() {
        #expect(step(a, -1).problem(now: t0) == .timePassed)
    }

    @Test func stepWithSpotAndFutureTimeIsReady() {
        #expect(step(a, 1).problem(now: t0) == nil)
        #expect(t0.wholeSecond == t0)
    }

    @Test func fractionsOfASecondAreDropped() {
        #expect((t0 + 0.9).wholeSecond == t0)
    }

    @Test func addedClickComesTwoSecondsAfterTheLatestOne() {
        #expect(ClickStep.following([step(a, 60), step(b, 30)], now: t0).date == t0 + 62)
    }

    @Test func firstClickDefaultsToFiveMinutesAhead() {
        #expect(ClickStep.following([], now: t0 + 0.4).date == t0 + 300)
    }

    @Test func addedClickIsNeverInThePast() {
        #expect(ClickStep.following([step(a, -500)], now: t0).date == t0 + 300)
    }

    @Test func countdownReachesZeroOnlyWhenTheClickIsDue() {
        #expect(countdownText(0.2) == "0:01")
        #expect(countdownText(0) == "0:00")
        #expect(countdownText(65) == "1:05")
        #expect(countdownText(3_725) == "1:02:05")
        #expect(countdownText(90_061) == "1d 1:01:01")
    }

    @Test func stepsSurviveSavingAndLoading() throws {
        let steps = [step(a, 10), step(nil, 20)]
        let data = try JSONEncoder().encode(steps)
        #expect(try JSONDecoder().decode([ClickStep].self, from: data) == steps)
    }
}

@Suite struct Running {
    @Test func refusesToStartWhenAStepIsNotReady() {
        #expect(ClickRun(steps: [step(a, 5), step(nil, 6)], now: t0) == nil)
        #expect(ClickRun(steps: [step(a, 5), step(b, 6)], now: t0) != nil)
    }

    @Test func refusesToStartWithNothingToClick() {
        #expect(ClickRun(steps: [], now: t0) == nil)
    }

    @Test func nothingIsClickedEarly() throws {
        var run = try #require(ClickRun(steps: [step(a, 5)], now: t0))
        var clicks: [CGPoint] = []
        run.fireDue(now: t0 + 4.999) { clicks.append($0); return nil }
        #expect(clicks.isEmpty)
        #expect(!run.isFinished)
    }

    @Test func eachSpotIsClickedOnceAtItsOwnTime() throws {
        var run = try #require(ClickRun(steps: [step(a, 5), step(b, 7)], now: t0))
        var clicks: [CGPoint] = []
        run.fireDue(now: t0 + 5) { clicks.append($0); return nil }
        run.fireDue(now: t0 + 6) { clicks.append($0); return nil }
        #expect(clicks == [a])
        #expect(run.next?.point == b)
        run.fireDue(now: t0 + 7) { clicks.append($0); return nil }
        run.fireDue(now: t0 + 8) { clicks.append($0); return nil }
        #expect(clicks == [a, b])
        #expect(run.isFinished)
    }

    @Test func clicksHappenInTimeOrderNotListOrder() throws {
        var run = try #require(ClickRun(steps: [step(b, 7), step(a, 5)], now: t0))
        var clicks: [CGPoint] = []
        run.fireDue(now: t0 + 7) { clicks.append($0); return nil }
        #expect(clicks == [a, b])
    }

    @Test func clicksWithTheSameTimeKeepListOrder() throws {
        var run = try #require(ClickRun(steps: [step(b, 5), step(a, 5)], now: t0))
        var clicks: [CGPoint] = []
        run.fireDue(now: t0 + 5) { clicks.append($0); return nil }
        #expect(clicks == [b, a])
    }

    @Test func clickThatIsFarTooLateIsMissedNotClicked() throws {
        let first = step(a, 5), second = step(b, 60)
        var run = try #require(ClickRun(steps: [first, second], now: t0))
        var clicks: [CGPoint] = []
        run.fireDue(now: t0 + 60) { clicks.append($0); return nil }
        #expect(clicks == [b])
        #expect(run.outcomes[first.id] == .missed(.tooLate))
        #expect(run.outcomes[second.id] == .clicked(t0 + 60))
    }

    @Test func blockedClickIsReportedWithItsReason() throws {
        let only = step(a, 5)
        var run = try #require(ClickRun(steps: [only], now: t0))
        run.fireDue(now: t0 + 5) { _ in .screenLocked }
        #expect(run.outcomes[only.id] == .missed(.screenLocked))
        #expect(run.isFinished)
    }
}

@MainActor @Suite struct Scheduling {
    @Test func realTimerClicksBothSpotsWithinFiftyMilliseconds() async throws {
        let start = Date()
        var clicks: [(CGPoint, Date)] = []
        let steps = [ClickStep(point: a, date: start + 0.4), ClickStep(point: b, date: start + 0.9)]
        let scheduler = ClickScheduler(click: { clicks.append(($0, Date())); return nil })
        #expect(scheduler.start(steps))
        try await Task.sleep(for: .seconds(1.3))
        try #require(clicks.map(\.0) == [a, b])
        for (click, step) in zip(clicks, steps) {
            let late = click.1.timeIntervalSince(step.date)
            #expect(late >= 0 && late < 0.05)
        }
        #expect(scheduler.run?.isFinished == true)
    }

    @Test func stoppingPreventsTheClick() async throws {
        var clicked = false
        let scheduler = ClickScheduler(click: { _ in clicked = true; return nil })
        #expect(scheduler.start([ClickStep(point: a, date: Date() + 0.3)]))
        scheduler.stop()
        try await Task.sleep(for: .seconds(0.6))
        #expect(!clicked)
        #expect(scheduler.run == nil)
    }

    @Test func preparesOnceBeforeEachClick() async throws {
        var log: [String] = []
        let scheduler = ClickScheduler(click: { _ in log.append("click"); return nil },
                                       prepare: { log.append("prepare") })
        let now = Date()
        #expect(scheduler.start([ClickStep(point: a, date: now + 1.2), ClickStep(point: b, date: now + 2.5)]))
        try await Task.sleep(for: .seconds(2.9))
        #expect(log == ["prepare", "click", "prepare", "click"])
    }
}
