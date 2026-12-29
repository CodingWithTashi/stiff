import AppKit

/// A strip at the top of the screen for as long as a script plays, so that playback is never taken
/// for a person at the keyboard. Clicks pass through it and it never takes the keyboard.
@MainActor
final class Banner {
    private let label = NSTextField(labelWithString: "")
    private let panel = NSPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)

    init() {
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        let box = NSView()
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.8).cgColor
        box.layer?.cornerRadius = 8
        box.addSubview(label)
        panel.contentView = box
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func show(_ text: String) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        label.stringValue = text
        label.sizeToFit()
        label.setFrameOrigin(NSPoint(x: 16, y: 8))
        let size = NSSize(width: label.frame.width + 32, height: label.frame.height + 16)
        panel.setFrame(
            NSRect(x: screen.midX - size.width / 2, y: screen.maxY - size.height - 8, width: size.width, height: size.height),
            display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}
