import AppKit
import ApplicationServices
import StiffCore

@MainActor
final class Engine: ObservableObject {
    @Published private(set) var endsAt: Date?
    @Published private(set) var needsPermission = false

    private var task: Task<Void, Never>?
    private var awake: NSObjectProtocol?
    private var log: RunLog?

    /// Shows the windows in order, each for its own time, until `seconds` have passed.
    func start(for seconds: TimeInterval, showing slots: [WindowList.Slot]) {
        stop()
        // Shows the macOS permission prompt if access hasn't been granted yet.
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        needsPermission = !AXIsProcessTrustedWithOptions(prompt)
        guard !needsPermission, !slots.isEmpty else { return }

        // Keeps the display on so there is something to look at.
        awake = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Showing windows in turn")
        let end = Date().addingTimeInterval(seconds)
        endsAt = end
        let log = RunLog()
        log.started(for: seconds)
        self.log = log
        task = Task { [weak self] in
            await Self.run(until: end, showing: slots, log: log)
            if !Task.isCancelled { self?.stop(because: "time is up") }
        }
    }

    func stop(because reason: String = "switched off") {
        log?.ended(reason)
        log = nil
        task?.cancel()
        task = nil
        endsAt = nil
        if let awake { ProcessInfo.processInfo.endActivity(awake) }
        awake = nil
    }

    private static func run(until end: Date, showing slots: [WindowList.Slot], log: RunLog) async {
        let chosen = slots.map(\.window)
        let seconds = Dictionary(uniqueKeysWithValues: slots.map { ($0.window, $0.seconds) })
        var current: AXUIElement?
        while !Task.isCancelled, end.timeIntervalSinceNow > 0 {
            if isTyping || isLocked {
                log.waiting(isLocked ? "screen locked" : "typing")
                try? await Task.sleep(for: .seconds(1))
                continue
            }
            let next = nextWindow(after: current, chosen: chosen, open: Windows.open())
            // With nothing else to show, look again shortly in case a window reopens.
            let delay = max(0, min(next.flatMap { seconds[$0] } ?? 5, end.timeIntervalSinceNow))
            let settle = min(0.5, delay)
            if let window = next {
                current = window
                Windows.raise(window)
                try? await Task.sleep(for: .seconds(settle))
                if Task.isCancelled { return }
                // Only count a switch once the window is really in front.
                if Windows.focused() == window {
                    log.switched(to: Windows.appName(of: window))
                    if let worked = EditorTabs.showNext(in: window) {
                        log.nextFile(in: Windows.appName(of: window), worked: worked)
                    }
                } else {
                    log.failed(to: Windows.appName(of: window))
                }
            } else {
                log.waiting("no other chosen window is open")
                try? await Task.sleep(for: .seconds(settle))
            }
            // By default macOS may fire a background app's timers seconds late.
            try? await Task.sleep(for: .seconds(delay - settle), tolerance: .milliseconds(50))
        }
    }

    /// A key was pressed in the last 3 seconds; switching now would send typing to the wrong window.
    private static var isTyping: Bool {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown) < 3
    }

    private static var isLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
