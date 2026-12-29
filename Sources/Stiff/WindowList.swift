import AppKit
import StiffCore

/// The open windows and the percentage typed for each. Kept until Stiff quits.
@MainActor
final class WindowList: ObservableObject {
    struct Slot {
        let window: AXUIElement
        let seconds: TimeInterval
    }

    @Published private(set) var windows: [AXUIElement] = []
    /// Empty until a percentage is edited; until then the split is equal.
    @Published private var typed: [AXUIElement: String] = [:]

    func refresh() {
        let open = Windows.open()
        // Keep the order steady; macOS lists the most recently used window first.
        windows = windows.filter(open.contains) + open.filter { !windows.contains($0) }
    }

    func text(for window: AXUIElement) -> String {
        guard typed.isEmpty else { return typed[window] ?? "0" }
        return windows.firstIndex(of: window).map { String(equalPercents(count: windows.count)[$0]) } ?? "0"
    }

    func set(_ text: String, for window: AXUIElement) {
        guard text != self.text(for: window) else { return }
        if typed.isEmpty { typed = Dictionary(uniqueKeysWithValues: windows.map { ($0, self.text(for: $0)) }) }
        typed[window] = text
    }

    func splitEqually() {
        typed = [:]
    }

    /// Nil if any box holds something that isn't a percentage.
    var percents: [Int]? {
        let values = windows.compactMap { percent(text(for: $0)) }
        return values.count == windows.count ? values : nil
    }

    /// The windows to show, in order, and how long each stays up. Nil if a percentage can't be read.
    func slots(average: TimeInterval) -> [Slot]? {
        percents.map { percents in
            zip(windows, secondsPerVisit(percents: percents, average: average))
                .filter { $0.1 > 0 }
                .map { Slot(window: $0.0, seconds: $0.1) }
        }
    }
}
