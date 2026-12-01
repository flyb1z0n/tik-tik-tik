import Foundation

@MainActor
final class TimerModel: ObservableObject {
    enum State { case idle, running, paused, done }

    static let presets = [5, 10, 15, 30, 45, 50, 60]

    @Published private(set) var minutes = 15
    @Published private(set) var state: State = .idle
    @Published private(set) var remaining: TimeInterval = 15 * 60

    /// Called after every change to `state` or `remaining`, with the previous state.
    var onChange: ((_ old: State) -> Void)?

    private var endDate: Date?
    private var ticker: Timer?
    private var activity: NSObjectProtocol?

    var total: TimeInterval { TimeInterval(minutes * 60) }
    var fractionLeft: Double { total > 0 ? remaining / total : 1 }
    var timeString: String {
        let s = max(0, Int(remaining.rounded(.up)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    func start(minutes m: Int, secondsLeft: TimeInterval? = nil) {
        let old = state
        minutes = m
        remaining = min(secondsLeft ?? total, total)
        run(from: old)
    }

    func toggle() {
        switch state {
        case .running: pause()
        case .idle, .paused: run(from: state)
        case .done: reset()
        }
    }

    func reset() {
        let old = state
        stopTicking()
        state = .idle
        remaining = total
        onChange?(old)
    }

    private func run(from old: State) {
        endDate = Date().addingTimeInterval(remaining)
        state = .running
        startTicking()
        onChange?(old)
    }

    private func pause() {
        tick()
        guard state == .running else { return }
        stopTicking()
        state = .paused
        onChange?(.running)
    }

    private func tick() {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 {
            stopTicking()
            state = .done
            onChange?(.running)
        } else {
            onChange?(state)
        }
    }

    private func startTicking() {
        stopTicking()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        ticker = t
        // Keep App Nap from delaying the alarm while the window is hidden.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep], reason: "Countdown running")
    }

    private func stopTicking() {
        ticker?.invalidate()
        ticker = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
}
