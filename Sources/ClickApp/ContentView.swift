import AppKit
import ClickCore
import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !model.hasPermission { permissionBanner }

            Picker("Bring to front first:", selection: $model.target) {
                Text("Nothing").tag(AppChoice?.none)
                Divider()
                ForEach(appChoices) { Text($0.name).tag(AppChoice?.some($0)) }
            }
            .fixedSize()
            .disabled(model.isArmed)

            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(model.steps.enumerated()), id: \.element.id) { index, step in
                    StepRow(model: model, number: index + 1, step: step)
                }
            }
            .disabled(model.isArmed)

            HStack {
                Button("Add Click", systemImage: "plus") { model.addStep() }
                    .disabled(model.isArmed)
                Button("Show Spots", systemImage: "scope") { model.showSpots() }
                    .disabled(model.steps.allSatisfy { $0.point == nil })
            }
            .buttonStyle(.borderless)

            Divider()

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    if let countdown = model.countdown {
                        Text("Next click in \(countdown)").font(.headline).monospacedDigit()
                    } else {
                        Text("Not running").font(.headline)
                    }
                    Text(hint)
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if model.isArmed {
                    Button("Stop", role: .destructive) { model.stop() }.controlSize(.large)
                } else {
                    Button("Start") { model.start() }
                        .controlSize(.large)
                        .buttonStyle(.borderedProminent)
                        .disabled(!model.canStart)
                }
            }
        }
        .padding(20)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The chosen app stays in the list even when it isn't running.
    private var appChoices: [AppChoice] {
        guard let target = model.target, !model.runningApps.contains(target) else { return model.runningApps }
        return [target] + model.runningApps
    }

    private var hint: String {
        if let target = model.target {
            "Don't move or resize the \(target.name) window after choosing spots. Keep the Mac unlocked with the lid open."
        } else {
            "Keep the window you want clicked in front, and the Mac unlocked with the lid open."
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").foregroundStyle(.orange)
            Text("macOS blocks clicks until you turn on ClickApp under Privacy & Security → Accessibility.")
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Allow…") { model.requestPermission() }
        }
        .padding(12)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct StepRow: View {
    let model: AppModel
    let number: Int
    let step: ClickStep

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text("\(number)")
                    .font(.headline).monospacedDigit()
                    .frame(width: 24, height: 24)
                    .background(.orange.opacity(0.2), in: Circle())
                DateTimeField(date: date, label: "Time for click \(number)")
                    .fixedSize()
                Button(spotTitle, systemImage: "scope") { model.chooseSpot(for: step) }
                    .help("Choose where on the screen to click")
                    .accessibilityLabel("Spot for click \(number): \(spotTitle)")
                Spacer(minLength: 0)
                if model.steps.count > 1 {
                    Button("Remove click \(number)", systemImage: "minus.circle") { model.remove(step) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            if let (text, color) = status {
                Text(text).font(.caption).foregroundStyle(color).padding(.leading, 34)
            }
        }
    }

    private var date: Binding<Date> {
        Binding(get: { step.date }, set: { new in
            if let index = model.steps.firstIndex(where: { $0.id == step.id }) {
                model.steps[index].date = new.wholeSecond
            }
        })
    }

    private var spotTitle: String {
        step.point.map { "\(Int($0.x)), \(Int($0.y))" } ?? "Choose Spot"
    }

    private var status: (String, Color)? {
        switch model.outcomes[step.id] {
        case .clicked(let date): return ("Clicked at \(date.formatted(date: .omitted, time: .standard))", .green)
        case .missed(let reason): return ("Missed: \(text(for: reason))", .red)
        case nil: break
        }
        if model.isArmed { return nil }
        switch step.problem(now: model.now) {
        case .noSpot: return ("Choose where to click", .secondary)
        case .timePassed: return ("This time has passed. Pick a later one.", .red)
        case nil: return nil
        }
    }

    private func text(for reason: MissReason) -> String {
        switch reason {
        case .tooLate: "the Mac was asleep or busy at that time"
        case .screenLocked: "the screen was locked"
        case .noPermission: "Accessibility permission was off"
        case .offScreen: "that spot isn't on a connected screen"
        case .appNotThere: "\(model.target?.name ?? "the app")'s window wasn't at that spot"
        }
    }
}

/// SwiftUI's own DatePicker can't show seconds on the Mac.
private struct DateTimeField: NSViewRepresentable {
    @Binding var date: Date
    let label: String
    @Environment(\.isEnabled) private var isEnabled

    func makeNSView(context: Context) -> NSDatePicker {
        let picker = NSDatePicker()
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = [.yearMonthDay, .hourMinuteSecond]
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.changed(_:))
        picker.setAccessibilityLabel(label)
        return picker
    }

    func updateNSView(_ picker: NSDatePicker, context: Context) {
        context.coordinator.date = $date
        if picker.dateValue != date { picker.dateValue = date }
        picker.isEnabled = isEnabled
    }

    func makeCoordinator() -> Coordinator { Coordinator(date: $date) }

    @MainActor final class Coordinator: NSObject {
        var date: Binding<Date>
        init(date: Binding<Date>) { self.date = date }
        @objc func changed(_ sender: NSDatePicker) { date.wrappedValue = sender.dateValue }
    }
}
