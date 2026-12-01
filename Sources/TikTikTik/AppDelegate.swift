import AppKit
import SwiftUI

/// Minimize and close both hide the window; the app lives on in the menu bar.
final class TikWindow: NSWindow {
    var onHide: (() -> Void)?
    override func performMiniaturize(_ sender: Any?) { onHide?() }
    override func miniaturize(_ sender: Any?) { onHide?() }
    override func performClose(_ sender: Any?) { onHide?() }
}

/// NSMenuItem that runs a closure.
final class ActionMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, key: String = "", handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func fire() { handler() }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = TimerModel()
    private let alarm = Alarm()
    private var window: TikWindow!
    private var status: StatusItemController!
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        window = makeWindow()
        status = StatusItemController(model: model,
                                      onClick: { [weak self] in self?.statusClicked() },
                                      makeMenu: { [weak self] in self?.statusMenu() ?? NSMenu() })
        model.onChange = { [weak self] old in
            guard let self else { return }
            if model.state == .done && old != .done { alarm.start() }
            if old == .done && model.state != .done { alarm.stop() }
            status.update()
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return handleKey(event) ? nil : event
        }
        // Give the menu bar a moment to place the item so the window can open under it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.showWindow() }
        // Testing aid: `open tik-tik-tik.app --args -secondsLeft 5` starts a 5-minute timer with 5s to go.
        let secondsLeft = UserDefaults.standard.double(forKey: "secondsLeft")
        if secondsLeft > 0 { model.start(minutes: 5, secondsLeft: secondsLeft) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    // MARK: - Window

    private func makeWindow() -> TikWindow {
        let root = ContentView(model: model,
                               onHover: { [weak self] in self?.setTrafficLights(visible: $0) })
        let hosting = NSHostingController(rootView: root)
        hosting.sizingOptions = .preferredContentSize
        let w = TikWindow(contentRect: .zero,
                          styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        w.contentViewController = hosting
        w.setContentSize(hosting.view.fittingSize)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.title = "tik-tik-tik"
        w.isMovableByWindowBackground = true
        w.backgroundColor = NSColor(white: 0.04, alpha: 1)
        w.appearance = NSAppearance(named: .darkAqua)
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.moveToActiveSpace]
        w.standardWindowButton(.zoomButton)?.isEnabled = false
        w.onHide = { [weak self] in self?.hideWindow() }
        setTrafficLights(visible: false, in: w)
        return w
    }

    private func setTrafficLights(visible: Bool, in w: NSWindow? = nil) {
        guard let w = w ?? window else { return }
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            for b in buttons { w.standardWindowButton(b)?.animator().alphaValue = visible ? 1 : 0 }
        }
    }

    /// Shows the window just below the menu-bar item, on whichever screen that item is on.
    private func showWindow() {
        if let anchor = status.buttonFrame, let visible = status.screen?.visibleFrame {
            let size = window.frame.size
            let x = min(max(anchor.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
            window.setFrameOrigin(NSPoint(x: x, y: anchor.minY - 8 - size.height))
        } else {
            window.center()
        }
        // An inactive app can't take focus on its own, so bring the window up regardless first.
        window.orderFrontRegardless()
        window.makeKey()
        NSApp.activate()
    }

    private func hideWindow() {
        window.orderOut(nil)
    }

    private func statusClicked() {
        if model.state == .done {
            model.reset()
            showWindow()
        } else if window.isVisible && window.isKeyWindow && NSApp.isActive {
            hideWindow()
        } else {
            showWindow()
        }
    }

    // MARK: - Keyboard

    /// 1–7 presets, space/return start or pause, r reset, m/esc hide. Any key stops the alarm.
    private func handleKey(_ event: NSEvent) -> Bool {
        guard event.window === window,
              event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return false }
        if model.state == .done {
            model.reset()
            return true
        }
        let chars = event.charactersIgnoringModifiers ?? ""
        if let n = Int(chars), (1...TimerModel.presets.count).contains(n) {
            model.select(minutes: TimerModel.presets[n - 1])
        } else if chars == " " || event.keyCode == 36 {
            model.toggle()
        } else if chars == "r" {
            model.reset()
        } else if chars == "m" || event.keyCode == 53 {
            hideWindow()
        } else {
            return false
        }
        return true
    }

    // MARK: - Menus

    private func statusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for m in TimerModel.presets {
            let item = ActionMenuItem("\(m) min") { [weak self] in self?.model.select(minutes: m) }
            item.state = model.minutes == m ? .on : .off
            if model.isLocked { item.isEnabled = false }
            menu.addItem(item)
        }
        menu.addItem(.separator())
        switch model.state {
        case .idle: menu.addItem(ActionMenuItem("Start \(model.minutes) min") { [weak self] in self?.model.toggle() })
        case .running: menu.addItem(ActionMenuItem("Pause") { [weak self] in self?.model.toggle() })
        case .paused: menu.addItem(ActionMenuItem("Resume") { [weak self] in self?.model.toggle() })
        case .done: menu.addItem(ActionMenuItem("Stop Alarm") { [weak self] in self?.model.reset() })
        }
        if model.state != .idle {
            menu.addItem(ActionMenuItem("Reset") { [weak self] in self?.model.reset() })
        }
        menu.addItem(ActionMenuItem("Show Window") { [weak self] in self?.showWindow() })
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem("Quit tik-tik-tik", key: "q") { NSApp.terminate(nil) })
        return menu
    }

    /// Not visible for an accessory app, but it makes ⌘W and ⌘Q work while the window is focused.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Hide Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quit tik-tik-tik", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        NSApp.mainMenu = main
    }
}
