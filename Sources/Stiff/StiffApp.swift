import StiffCore
import SwiftUI

@main
struct StiffApp: App {
    @StateObject private var engine = Engine()
    @StateObject private var list = WindowList()

    var body: some Scene {
        MenuBarExtra {
            Panel(engine: engine, list: list)
        } label: {
            Image(nsImage: engine.endsAt == nil && engine.playing == nil ? Self.offIcon : Self.onIcon)
                .accessibilityLabel("Stiff")
        }
        .menuBarExtraStyle(.window)
    }

    private static let offIcon = icon("globe")
    private static let onIcon = icon("globe.americas.fill")

    /// The menu bar ignores SwiftUI font sizes, so the symbol is sized here.
    private static func icon(_ symbol: String) -> NSImage {
        let size = NSImage.SymbolConfiguration(pointSize: 17, weight: .medium)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Stiff")?
            .withSymbolConfiguration(size) ?? NSImage()
        image.isTemplate = true // follows the menu bar's light or dark look
        return image
    }
}

struct Panel: View {
    @ObservedObject var engine: Engine
    @ObservedObject var list: WindowList
    // Text, not numbers: a number field only saves on Return, so flipping the switch
    // right after typing would run for the old time.
    @AppStorage("runHours") private var hours = "4"
    @AppStorage("runMinutes") private var minutes = "0"
    @AppStorage("secondsEach") private var each = "45"
    @AppStorage("script") private var script = ""
    @State private var scripts: [String] = []
    @State private var scriptProblem: String?
    private let folder = ScriptFolder()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: running) {
                Text("Rotate windows").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .disabled(engine.playing != nil || engine.endsAt == nil && !canStart)

            if let status = engine.playing {
                HStack(alignment: .firstTextBaseline) {
                    Text("Playing \(status)").fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Stop") { engine.stop() }
                }
            } else if let end = engine.endsAt {
                HStack {
                    Text("Time left")
                    Spacer()
                    Text(timerInterval: Date()...max(end, Date()), countsDown: true).monospacedDigit()
                }
            } else {
                HStack(spacing: 4) {
                    Text("Time")
                    Spacer()
                    field("Hours", $hours)
                    Text("h")
                    field("Minutes", $minutes).padding(.leading, 6)
                    Text("m")
                }
                HStack(spacing: 4) {
                    Text("Average per window")
                    Spacer()
                    field("Average seconds per window", $each)
                    Text("sec")
                }
                if !list.windows.isEmpty {
                    Divider()
                    ForEach(list.windows, id: \.self) { window in
                        HStack(spacing: 4) {
                            Text(label(for: window)).lineLimit(1).truncationMode(.tail)
                            Spacer()
                            field("Percent for \(label(for: window))", share(of: window))
                            Text("%")
                        }
                    }
                    HStack {
                        Text(total).foregroundStyle(.secondary)
                        Spacer()
                        Button("Split equally", action: list.splitEqually)
                    }
                }
                Divider()
                HStack(spacing: 4) {
                    Text("Script")
                    Spacer()
                    Picker("Script", selection: $script) {
                        ForEach(scripts, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 180)
                    .onChange(of: script) { scriptProblem = nil }
                }
                HStack {
                    Button("Play in editors", action: play).disabled(!canPlay)
                    Spacer()
                    Button("Show scripts") { NSWorkspace.shared.open(folder.url) }
                }
                Text(scriptNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if engine.needsPermission {
                Text("Allow Stiff in System Settings > Privacy & Security > Accessibility, then switch on again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
            Button("Quit Stiff") {
                engine.stop(because: "Stiff quit")
                NSApp.terminate(nil)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(width: 320)
        .onAppear(perform: refresh)
        // In case the panel is kept between openings, refresh each time it comes up too.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in refresh() }
    }

    private var length: TimeInterval? { runLength(hours: hours, minutes: minutes) }
    private var slots: [WindowList.Slot]? { secondsEach(each).flatMap { list.slots(average: $0) } }

    /// Without Accessibility access the list is empty, but the switch must still work to ask for it.
    private var canStart: Bool {
        guard length != nil, let slots else { return false }
        return !slots.isEmpty || !AXIsProcessTrusted()
    }

    /// The chosen windows that belong to an editor a script can play in.
    private var editors: [AXUIElement] {
        (slots ?? []).map(\.window).filter(EditorTabs.knows)
    }

    /// As with the switch: without Accessibility access, the button must still work to ask for it.
    private var canPlay: Bool {
        !script.isEmpty && (!editors.isEmpty || !AXIsProcessTrusted())
    }

    /// What's wrong with the script, else how the last one ended, else what the button does.
    private var scriptNote: String {
        scriptProblem ?? engine.lastPlayback.map { "Last script: \($0). The trace is in ~/Library/Logs/Stiff." }
            ?? "Plays once in the VS Code, Xcode and Android Studio windows above that aren't at 0%."
    }

    private func play() {
        refresh()
        do {
            let steps = try folder.script(named: script)
            scriptProblem = nil
            engine.play(steps, named: script, in: editors)
        } catch {
            scriptProblem = "\(script): \(error)"
        }
    }

    private var total: String {
        guard let percents = list.percents else { return "Use whole numbers" }
        let sum = percents.reduce(0, +)
        return sum == 100 || sum == 0 ? "Total \(sum)%" : "Total \(sum)%, scaled to 100%"
    }

    private func refresh() {
        // The list is fixed during a run; the run keeps the windows it started with.
        if engine.endsAt == nil, engine.playing == nil { list.refresh() }
        folder.prepare()
        scripts = folder.names()
        if !scripts.contains(script) { script = scripts.first ?? "" }
    }

    private func label(for window: AXUIElement) -> String {
        let app = Windows.appName(of: window), title = Windows.title(of: window)
        return title.isEmpty || title == app ? app : "\(app): \(title)"
    }

    private func share(of window: AXUIElement) -> Binding<String> {
        Binding { list.text(for: window) } set: { list.set($0, for: window) }
    }

    private func field(_ name: String, _ text: Binding<String>) -> some View {
        TextField(name, text: text)
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .frame(width: 40)
    }

    private var running: Binding<Bool> {
        Binding {
            engine.endsAt != nil
        } set: { on in
            refresh()
            guard on, let length, let slots else { return engine.stop() }
            engine.start(for: length, showing: slots)
        }
    }
}
