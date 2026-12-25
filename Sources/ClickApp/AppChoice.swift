import AppKit
import ClickCore

/// An app that can be brought to the front, as clicking it in the Dock would.
struct AppChoice: Codable, Identifiable, Hashable {
    let id: String  // bundle identifier
    let name: String

    static func == (a: AppChoice, b: AppChoice) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// Apps with a Dock icon, except this one.
    @MainActor
    static func running() -> [AppChoice] {
        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0 != .current }
            .compactMap { app in app.bundleIdentifier.map { AppChoice(id: $0, name: app.localizedName ?? $0) } }
        return Set(apps).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The running copy if there is one: macOS can't always look an app up by identifier.
    @MainActor
    private var url: URL? {
        NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.bundleURL
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }

    @MainActor
    var isActive: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id }

    /// Also restores a minimized window, and opens the app if it was closed.
    @MainActor
    func bringToFront() async {
        guard let url else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    @MainActor
    func isInFront(at point: CGPoint) -> Bool {
        let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: id).map(\.processIdentifier))
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        let windows = (list as? [[CFString: Any]] ?? []).compactMap { info -> ScreenWindow? in
            guard let pid = info[kCGWindowOwnerPID] as? Int32, let layer = info[kCGWindowLayer] as? Int,
                  let bounds = info[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  (info[kCGWindowAlpha] as? Double ?? 1) > 0 else { return nil }
            return ScreenWindow(ownerPID: pid, layer: layer, frame: frame)
        }
        return click(at: point, wouldReach: pids, in: windows)
    }
}
