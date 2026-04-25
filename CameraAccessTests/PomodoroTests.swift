/*
 * Pomodoro Tests
 * 番茄钟 - 模型、设置、历史持久化的纯逻辑测试
 */

import Foundation
import XCTest

@testable import CameraAccess

final class PomodoroTests: XCTestCase {

    // MARK: - PomodoroSettings

    func testDefaultSettings() {
        let s = PomodoroSettings.default
        XCTAssertEqual(s.workMinutes, 25)
        XCTAssertEqual(s.shortBreakMinutes, 5)
        XCTAssertEqual(s.longBreakMinutes, 15)
        XCTAssertEqual(s.cyclesBeforeLongBreak, 4)
    }

    func testDurationSecondsForPhase() {
        let s = PomodoroSettings(workMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, cyclesBeforeLongBreak: 4)
        XCTAssertEqual(s.durationSeconds(for: .work), 25 * 60)
        XCTAssertEqual(s.durationSeconds(for: .shortBreak), 5 * 60)
        XCTAssertEqual(s.durationSeconds(for: .longBreak), 15 * 60)
        XCTAssertEqual(s.durationSeconds(for: .idle), 0)
    }

    // MARK: - PomodoroSession

    func testSessionDurationSeconds() {
        let start = Date()
        let end = start.addingTimeInterval(1500)
        let session = PomodoroSession(phase: .work, startDate: start, endDate: end, completed: true)
        XCTAssertEqual(session.durationSeconds, 1500)
    }

    func testSessionCodableRoundTrip() throws {
        let original = PomodoroSession(
            phase: .work,
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: Date(timeIntervalSince1970: 1_700_001_500),
            completed: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try encoder.encode(original)
        let decoded = try decoder.decode(PomodoroSession.self, from: data)
        XCTAssertEqual(original, decoded)
    }

    // MARK: - PomodoroHistoryStore

    private func freshStore() -> PomodoroHistoryStore {
        let suiteName = "PomodoroTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return PomodoroHistoryStore(defaults: defaults)
    }

    func testSaveAndLoadAll() {
        let store = freshStore()
        XCTAssertTrue(store.loadAll().isEmpty)

        let s1 = PomodoroSession(phase: .work, startDate: Date(), endDate: Date().addingTimeInterval(60), completed: true)
        store.save(s1)
        XCTAssertEqual(store.loadAll().count, 1)
        XCTAssertEqual(store.loadAll().first?.id, s1.id)
    }

    func testTodayCompletedWorkCountIgnoresOlderDays() {
        let store = freshStore()
        let cal = Calendar.current

        let yesterday = cal.date(byAdding: .day, value: -1, to: Date())!
        store.save(PomodoroSession(phase: .work, startDate: yesterday, endDate: yesterday.addingTimeInterval(60), completed: true))
        store.save(PomodoroSession(phase: .work, startDate: Date(), endDate: Date().addingTimeInterval(60), completed: true))
        store.save(PomodoroSession(phase: .work, startDate: Date(), endDate: Date().addingTimeInterval(60), completed: true))

        XCTAssertEqual(store.todayCompletedWorkCount(), 2)
    }

    func testSettingsRoundTrip() {
        let store = freshStore()
        XCTAssertEqual(store.loadSettings(), .default)

        let custom = PomodoroSettings(workMinutes: 50, shortBreakMinutes: 10, longBreakMinutes: 20, cyclesBeforeLongBreak: 3)
        store.saveSettings(custom)
        XCTAssertEqual(store.loadSettings(), custom)
    }

    func testRunningStateRoundTrip() {
        let store = freshStore()
        XCTAssertNil(store.loadRunningState())

        let state = PomodoroHistoryStore.RunningState(
            phase: .work,
            phaseStartDate: Date(timeIntervalSince1970: 1_700_000_000),
            phaseDurationSeconds: 1500,
            completedWorksInCycle: 2
        )
        store.saveRunningState(state)
        let loaded = store.loadRunningState()
        XCTAssertEqual(loaded?.phase, .work)
        XCTAssertEqual(loaded?.phaseDurationSeconds, 1500)
        XCTAssertEqual(loaded?.completedWorksInCycle, 2)

        store.saveRunningState(nil)
        XCTAssertNil(store.loadRunningState())
    }

    // MARK: - Phase localization keys

    func testPhaseLocalizationKeys() {
        XCTAssertEqual(PomodoroPhase.idle.localizedNameKey, "pomodoro.phase.idle")
        XCTAssertEqual(PomodoroPhase.work.localizedNameKey, "pomodoro.phase.work")
        XCTAssertEqual(PomodoroPhase.shortBreak.localizedNameKey, "pomodoro.phase.shortBreak")
        XCTAssertEqual(PomodoroPhase.longBreak.localizedNameKey, "pomodoro.phase.longBreak")
    }

    // MARK: - Auto-cycle rule

    /// Documents the long-break rule: every Nth completed work routes to long break.
    func testLongBreakRouting() {
        let cyclesBeforeLong = 4

        // Simulate completing N work phases sequentially.
        var completedInCycle = 0
        var lastBreakWasLong: [Bool] = []
        for _ in 1...cyclesBeforeLong {
            completedInCycle += 1
            let isLong = completedInCycle >= cyclesBeforeLong
            if isLong { completedInCycle = 0 }
            lastBreakWasLong.append(isLong)
        }
        XCTAssertEqual(lastBreakWasLong, [false, false, false, true])
    }
}
