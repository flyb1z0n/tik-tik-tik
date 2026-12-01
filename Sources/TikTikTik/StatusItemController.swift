import AppKit

/// The menu-bar item: dot icon when idle, dot-matrix countdown when a timer is active.
/// Left click runs `onClick`; right click (or control-click) opens the menu.
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let model: TimerModel
    private let onClick: () -> Void
    private let makeMenu: () -> NSMenu
    private var shown = ""
    private var blinkTimer: Timer?
    private var blinkOn = true

    init(model: TimerModel, onClick: @escaping () -> Void, makeMenu: @escaping () -> NSMenu) {
        self.model = model
        self.onClick = onClick
        self.makeMenu = makeMenu
        super.init()
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }
        update()
    }

    func update() {
        if model.state == .done { startBlinking() } else { stopBlinking() }
        let time = model.timeString
        let key: String
        switch model.state {
        case .idle: key = "idle"
        case .running: key = "run \(time)"
        case .paused: key = "pause \(time)"
        case .done: key = "done \(blinkOn)"
        }
        guard key != shown, let button = item.button else { return }
        shown = key
        switch model.state {
        case .idle:
            button.image = DotImages.idle
            button.toolTip = "tik-tik-tik"
        case .running:
            button.image = DotImages.time(time)
            button.toolTip = "\(time) left"
        case .paused:
            button.image = DotImages.time(time, alpha: 0.45)
            button.toolTip = "Paused, \(time) left"
        case .done:
            button.image = DotImages.time("00:00", alpha: blinkOn ? 1 : 0.25)
            button.toolTip = "Time's up. Click to stop the alarm"
        }
        button.setAccessibilityLabel(button.toolTip)
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            item.menu = makeMenu()
            item.button?.performClick(nil)
            item.menu = nil
        } else {
            onClick()
        }
    }

    private func startBlinking() {
        guard blinkTimer == nil else { return }
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.blinkOn.toggle()
                self.update()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        blinkTimer = t
    }

    private func stopBlinking() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        blinkOn = true
    }
}
