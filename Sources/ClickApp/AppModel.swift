import AppKit
import ClickCore
import Observation

@MainActor @Observable
final class AppModel {
    private(set) var outcomes: [UUID: Outcome] = [:]
    private(set) var isArmed = false
    private(set) var hasPermission = AXIsProcessTrusted()
    private(set) var now = Date()

    var steps: [ClickStep] {
        didSet {
            // An edited step's old result no longer describes it.
            for old in oldValue where steps.first(where: { $0.id == old.id }) != old { outcomes[old.id] = nil }
            if let data = try? JSONEncoder().encode(steps) { UserDefaults.standard.set(data, forKey: Self.stepsKey) }
        }
    }

    /// The app to bring to the front before clicking, or nil to click whatever is there.
    var target: AppChoice? {
        didSet {
            if let data = try? JSONEncoder().encode(target) { UserDefaults.standard.set(data, forKey: Self.targetKey) }
        }
    }
    private(set) var runningApps = AppChoice.running()

    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored var onTick: () -> Void = {}
    @ObservationIgnored private var scheduler: ClickScheduler!
    @ObservationIgnored private var keepAwake: NSObjectProtocol?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private let picker = SpotPicker()
    @ObservationIgnored private let markers = SpotMarkers()
    private static let stepsKey = "steps"
    private static let targetKey = "targetApp"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.stepsKey),
           let saved = try? JSONDecoder().decode([ClickStep].self, from: data), !saved.isEmpty {
            steps = saved
        } else {
            let first = ClickStep.following([], now: Date())
            steps = [first, ClickStep.following([first], now: Date())]
        }
        target = UserDefaults.standard.data(forKey: Self.targetKey)
            .flatMap { try? JSONDecoder().decode(AppChoice?.self, from: $0) } ?? nil
        scheduler = ClickScheduler(
            click: { [weak self] in MouseClicker.click(at: $0, in: self?.target) },
            prepare: { [weak self] in self?.prepareToClick() },
            changed: { [weak self] in self?.scheduleChanged() })

        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        ticker.fireDate = Date().wholeSecond + 1
        ticker.tolerance = 0.05
        RunLoop.main.add(ticker, forMode: .common)
        self.ticker = ticker
    }

    var canStart: Bool { !steps.isEmpty && steps.allSatisfy { $0.problem(now: now) == nil } }

    var countdown: String? {
        guard isArmed, let next = scheduler.run?.next else { return nil }
        return countdownText(next.date.timeIntervalSince(now))
    }

    func start() {
        guard hasPermission else { return requestPermission() }
        markers.hide()
        window?.makeFirstResponder(nil)
        outcomes = [:]
        now = Date()
        isArmed = true
        guard scheduler.start(steps) else {
            isArmed = false
            return
        }
        keepAwake = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled, .idleDisplaySleepDisabled, .latencyCritical],
            reason: "Waiting to click at the scheduled time")
        onTick()
    }

    func stop() {
        scheduler.stop()
        disarm()
    }

    func addStep() { steps.append(.following(steps, now: Date())) }

    func remove(_ step: ClickStep) { steps.removeAll { $0.id == step.id } }

    func chooseSpot(for step: ClickStep) {
        guard let number = steps.firstIndex(where: { $0.id == step.id }).map({ $0 + 1 }) else { return }
        markers.hide()
        window?.orderOut(nil)
        Task {
            // Show the app first, so its buttons are visible to choose from.
            if let target {
                await target.bringToFront()
                try? await Task.sleep(for: .seconds(0.5))
            }
            picker.pick(number: number) { [self] point in
                if let point, let index = steps.firstIndex(where: { $0.id == step.id }) { steps[index].point = point }
                window?.makeKeyAndOrderFront(nil)
                NSApp.activate()
            }
        }
    }

    func showSpots() { markers.show(steps) }

    func requestPermission() {
        // Adds the app to the Accessibility list and offers to open System Settings.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    private func tick() {
        now = Date()
        let trusted = AXIsProcessTrusted()
        if trusted != hasPermission { hasPermission = trusted }
        let apps = AppChoice.running()
        if apps != runningApps { runningApps = apps }
        onTick()
    }

    private func prepareToClick() {
        // Get out of the way first, so the click can't land on this app's own window.
        NSApp.hide(nil)
        guard let target else { return }
        // Between clicks, leave an app that is already in front alone: whatever the last click opened should stay open.
        let isFirstClick = scheduler.run?.outcomes.isEmpty ?? true
        if isFirstClick || !target.isActive { Task { await target.bringToFront() } }
    }

    private func scheduleChanged() {
        guard let run = scheduler.run else { return }
        now = Date()
        outcomes = run.outcomes
        if run.isFinished {
            disarm()
            NSApp.unhideWithoutActivation()
            window?.orderFront(nil)
        }
    }

    private func disarm() {
        isArmed = false
        if let keepAwake { ProcessInfo.processInfo.endActivity(keepAwake) }
        keepAwake = nil
        onTick()
    }
}
