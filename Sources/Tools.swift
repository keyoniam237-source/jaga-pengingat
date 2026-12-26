import AppKit

// MARK: - Tasbih digital

final class TasbihModel: ObservableObject {
    struct Phase { let text: String; let target: Int }
    static let phases = [Phase(text: "Subhanallah", target: 33),
                         Phase(text: "Alhamdulillah", target: 33),
                         Phase(text: "Allahu Akbar", target: 34)]

    @Published var freeMode = false { didSet { reset() } }
    @Published private(set) var phaseIndex = 0
    @Published private(set) var count = 0
    @Published private(set) var today = 0
    @Published private(set) var roundsToday = 0

    var onChange: (() -> Void)?
    var onRoundComplete: (() -> Void)?

    private let defaults = UserDefaults.standard
    private var dayKey = ""

    init() {
        dayKey = defaults.string(forKey: "tasbih.day") ?? ""
        if dayKey == Store.todayKey {
            today = defaults.integer(forKey: "tasbih.today")
            roundsToday = defaults.integer(forKey: "tasbih.rounds")
        }
    }

    var label: String { freeMode ? "Dzikir" : Self.phases[phaseIndex].text }
    var target: Int { freeMode ? 0 : Self.phases[phaseIndex].target }
    var maju: Double { freeMode ? Double(count % 100) / 100 : target > 0 ? Double(count) / Double(target) : 0 }
    var countText: String { freeMode ? "\(count)" : "\(count)/\(target)" }

    func tap() {
        rollDay()
        count += 1
        today += 1
        if !freeMode && count >= target {
            NSSound(named: NSSound.Name("Tink"))?.play()
            count = 0
            if phaseIndex == Self.phases.count - 1 {
                phaseIndex = 0
                roundsToday += 1
                onRoundComplete?()
            } else {
                phaseIndex += 1
            }
        }
        persist()
        onChange?()
    }

    func reset() {
        phaseIndex = 0
        count = 0
        onChange?()
    }

    private func rollDay() {
        let k = Store.todayKey
        if k != dayKey { dayKey = k; today = 0; roundsToday = 0 }
    }

    private func persist() {
        defaults.set(dayKey, forKey: "tasbih.day")
        defaults.set(today, forKey: "tasbih.today")
        defaults.set(roundsToday, forKey: "tasbih.rounds")
    }
}

// MARK: - Timer fokus (Pomodoro)

final class FocusTimer: ObservableObject {
    enum Mode { case focus, rest }

    @Published private(set) var running = false
    @Published private(set) var paused = false
    @Published private(set) var mode: Mode = .focus
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var total: TimeInterval = 0
    @Published private(set) var sessionsToday = 0

    var onTick: (() -> Void)?
    var onStateChange: (() -> Void)?
    var onFinish: ((Mode) -> Void)?

    private var endDate: Date?
    private var timer: Timer?
    private var dayKey = ""

    init() {
        dayKey = UserDefaults.standard.string(forKey: "focus.day") ?? ""
        if dayKey == Store.todayKey { sessionsToday = UserDefaults.standard.integer(forKey: "focus.sessions") }
    }

    var timeText: String {
        let s = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
    var progress: Double { total > 0 ? max(0, min(1, 1 - remaining / total)) : 0 }
    var modeLabel: String { mode == .focus ? "Fokus" : "Istirahat" }

    func start(_ m: Mode, minutes: Int) {
        mode = m
        total = TimeInterval(max(1, minutes) * 60)
        remaining = total
        endDate = Date().addingTimeInterval(total)
        running = true
        paused = false
        timer?.invalidate()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        onStateChange?()
        onTick?()
    }

    func togglePause() {
        guard running else { return }
        if paused {
            endDate = Date().addingTimeInterval(remaining)
            paused = false
        } else {
            paused = true
        }
        onStateChange?()
        onTick?()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        running = false
        paused = false
        remaining = 0
        onStateChange?()
        onTick?()
    }

    private func tick() {
        guard running, !paused, let end = endDate else { return }
        remaining = max(0, end.timeIntervalSinceNow)
        onTick?()
        if remaining <= 0 {
            timer?.invalidate()
            timer = nil
            running = false
            if mode == .focus {
                let k = Store.todayKey
                if k != dayKey { dayKey = k; sessionsToday = 0 }
                sessionsToday += 1
                UserDefaults.standard.set(dayKey, forKey: "focus.day")
                UserDefaults.standard.set(sessionsToday, forKey: "focus.sessions")
            }
            onStateChange?()
            onFinish?(mode)
        }
    }
}
