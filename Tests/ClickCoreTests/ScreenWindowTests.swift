import CoreGraphics
import Testing
@testable import ClickCore

@Suite struct FrontWindow {
    private let spot = CGPoint(x: 50, y: 50)
    private let around = CGRect(x: 0, y: 0, width: 100, height: 100)
    private let elsewhere = CGRect(x: 500, y: 500, width: 100, height: 100)

    @Test func clickReachesTheFrontmostWindowAtTheSpot() {
        let windows = [ScreenWindow(ownerPID: 1, layer: 0, frame: elsewhere),
                       ScreenWindow(ownerPID: 2, layer: 0, frame: around),
                       ScreenWindow(ownerPID: 3, layer: 0, frame: around)]
        #expect(click(at: spot, wouldReach: [2], in: windows))
        #expect(!click(at: spot, wouldReach: [1], in: windows))
        #expect(!click(at: spot, wouldReach: [3], in: windows))
    }

    @Test func otherAppsOverlaysAreIgnored() {
        let windows = [ScreenWindow(ownerPID: 1, layer: 25, frame: around),
                       ScreenWindow(ownerPID: 2, layer: 0, frame: around)]
        #expect(click(at: spot, wouldReach: [2], in: windows))
    }

    @Test func clickReachesTheAppsOwnMenuOutsideItsWindow() {
        let windows = [ScreenWindow(ownerPID: 2, layer: 101, frame: around),
                       ScreenWindow(ownerPID: 1, layer: 0, frame: around)]
        #expect(click(at: spot, wouldReach: [2], in: windows))
    }

    @Test func clickReachesNobodyWhereThereIsNoWindow() {
        #expect(!click(at: spot, wouldReach: [1], in: [ScreenWindow(ownerPID: 1, layer: 0, frame: elsewhere)]))
    }
}
