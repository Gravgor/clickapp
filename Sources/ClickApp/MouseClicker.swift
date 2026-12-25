import AppKit
import ClickCore

enum MouseClicker {
    /// Left-clicks once at `point`, but only on `app`'s own windows if an app is given.
    /// Returns why it could not, or nil if the click was sent.
    @MainActor
    static func click(at point: CGPoint, in app: AppChoice?) -> MissReason? {
        guard AXIsProcessTrusted() else { return .noPermission }
        guard !isScreenLocked else { return .screenLocked }
        guard isOnScreen(point) else { return .offScreen }
        if let app, !app.isInFront(at: point) { return .appNotThere }

        let source = CGEventSource(stateID: .hidSystemState)
        func post(_ type: CGEventType) {
            let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = []  // a key held on the keyboard must not turn this into a Cmd- or Ctrl-click
            if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: 1) }
            event?.post(tap: .cghidEventTap)
        }
        // Short gaps: some apps ignore a press that arrives before the hover, or a zero-length press.
        post(.mouseMoved)
        usleep(20_000)
        post(.leftMouseDown)
        usleep(50_000)
        post(.leftMouseUp)
        return nil
    }

    private static func isOnScreen(_ point: CGPoint) -> Bool {
        var count: UInt32 = 0
        return CGGetDisplaysWithPoint(point, 0, nil, &count) == .success && count > 0
    }

    private static var isScreenLocked: Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return true }
        let locked = session["CGSSessionScreenIsLocked"] as? Bool ?? false
        let onConsole = session["kCGSSessionOnConsoleKey"] as? Bool ?? true
        return locked || !onConsole
    }
}
