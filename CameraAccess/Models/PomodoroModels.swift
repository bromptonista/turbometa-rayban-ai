/*
 * Pomodoro Models
 * 番茄钟数据模型 - 阶段、会话、设置
 */

import Foundation

enum PomodoroPhase: String, Codable, CaseIterable {
    case idle
    case work
    case shortBreak
    case longBreak

    var localizedNameKey: String {
        switch self {
        case .idle: return "pomodoro.phase.idle"
        case .work: return "pomodoro.phase.work"
        case .shortBreak: return "pomodoro.phase.shortBreak"
        case .longBreak: return "pomodoro.phase.longBreak"
        }
    }
}

struct PomodoroSession: Codable, Identifiable, Equatable {
    let id: UUID
    let phase: PomodoroPhase
    let startDate: Date
    let endDate: Date
    let completed: Bool

    init(id: UUID = UUID(), phase: PomodoroPhase, startDate: Date, endDate: Date, completed: Bool) {
        self.id = id
        self.phase = phase
        self.startDate = startDate
        self.endDate = endDate
        self.completed = completed
    }

    var durationSeconds: Int {
        max(0, Int(endDate.timeIntervalSince(startDate)))
    }
}

struct PomodoroSettings: Codable, Equatable {
    var workMinutes: Int
    var shortBreakMinutes: Int
    var longBreakMinutes: Int
    var cyclesBeforeLongBreak: Int

    static let `default` = PomodoroSettings(
        workMinutes: 25,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        cyclesBeforeLongBreak: 4
    )

    func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .work: return workMinutes * 60
        case .shortBreak: return shortBreakMinutes * 60
        case .longBreak: return longBreakMinutes * 60
        case .idle: return 0
        }
    }
}
