import CoreGraphics

/// An on-screen window, as listed by the window server.
public struct ScreenWindow: Equatable, Sendable {
    public var ownerPID: Int32
    /// 0 is an ordinary window. Menus, the Dock and floating overlays use other layers.
    public var layer: Int
    public var frame: CGRect

    public init(ownerPID: Int32, layer: Int, frame: CGRect) {
        self.ownerPID = ownerPID
        self.layer = layer
        self.frame = frame
    }
}

/// Whether a click at `point` would land on one of `pids`. `windows` must be ordered front to back.
/// Other apps' overlays are ignored, because many are invisible and let clicks through.
public func click(at point: CGPoint, wouldReach pids: Set<Int32>, in windows: [ScreenWindow]) -> Bool {
    let front = windows.first { $0.frame.contains(point) && ($0.layer == 0 || pids.contains($0.ownerPID)) }
    return front.map { pids.contains($0.ownerPID) } ?? false
}
