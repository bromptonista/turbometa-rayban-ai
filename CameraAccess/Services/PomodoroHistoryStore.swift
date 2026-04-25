/*
 * Pomodoro History Store
 * 番茄钟历史与设置持久化 - UserDefaults JSON
 */

import Foundation

final class PomodoroHistoryStore {
    static let shared = PomodoroHistoryStore()

    private let historyKey = "pomodoro.history"
    private let settingsKey = "pomodoro.settings"
    private let runningStateKey = "pomodoro.runningState"
    private let notifAuthCachedKey = "pomodoro.notifAuthRequested"

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    // MARK: - History

    func save(_ session: PomodoroSession) {
        var all = loadAll()
        all.append(session)
        persist(all)
    }

    func loadAll() -> [PomodoroSession] {
        guard let data = defaults.data(forKey: historyKey),
              let sessions = try? decoder.decode([PomodoroSession].self, from: data) else {
            return []
        }
        return sessions
    }

    func today() -> [PomodoroSession] {
        let cal = Calendar.current
        return loadAll().filter { cal.isDateInToday($0.startDate) }
    }

    func todayCompletedWorkCount() -> Int {
        today().filter { $0.phase == .work && $0.completed }.count
    }

    func clearHistory() {
        defaults.removeObject(forKey: historyKey)
    }

    private func persist(_ sessions: [PomodoroSession]) {
        guard let data = try? encoder.encode(sessions) else { return }
        defaults.set(data, forKey: historyKey)
    }

    // MARK: - Settings

    func loadSettings() -> PomodoroSettings {
        guard let data = defaults.data(forKey: settingsKey),
              let settings = try? decoder.decode(PomodoroSettings.self, from: data) else {
            return .default
        }
        return settings
    }

    func saveSettings(_ settings: PomodoroSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        defaults.set(data, forKey: settingsKey)
    }

    // MARK: - Running State (for app-kill recovery)

    struct RunningState: Codable {
        let phase: PomodoroPhase
        let phaseStartDate: Date
        let phaseDurationSeconds: Int
        let completedWorksInCycle: Int
    }

    func saveRunningState(_ state: RunningState?) {
        guard let state = state, let data = try? encoder.encode(state) else {
            defaults.removeObject(forKey: runningStateKey)
            return
        }
        defaults.set(data, forKey: runningStateKey)
    }

    func loadRunningState() -> RunningState? {
        guard let data = defaults.data(forKey: runningStateKey),
              let state = try? decoder.decode(RunningState.self, from: data) else {
            return nil
        }
        return state
    }

    // MARK: - Notification authorization cache

    var hasRequestedNotificationAuth: Bool {
        get { defaults.bool(forKey: notifAuthCachedKey) }
        set { defaults.set(newValue, forKey: notifAuthCachedKey) }
    }
}
