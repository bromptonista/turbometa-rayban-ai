/*
 * Pomodoro Intents + Manager
 * 番茄钟 - 状态机、Siri 快捷指令
 */

import AppIntents
import Combine
import Foundation
import UIKit
import UserNotifications

// MARK: - Notification Names

extension Notification.Name {
    static let pomodoroStateChanged = Notification.Name("pomodoroStateChanged")
}

// MARK: - Pomodoro Manager

@MainActor
final class PomodoroManager: ObservableObject {
    static let shared = PomodoroManager()

    @Published private(set) var currentPhase: PomodoroPhase = .idle
    @Published private(set) var remainingSeconds: Int = 0
    @Published private(set) var phaseDurationSeconds: Int = 0
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var completedWorksInCycle: Int = 0
    @Published private(set) var todayCompletedWorkCount: Int = 0
    @Published var settings: PomodoroSettings

    private let store: PomodoroHistoryStore
    private let tts = TTSService.shared
    private var phaseStartDate: Date?
    private var tickTask: Task<Void, Never>?
    private var scheduledNotificationIDs: [String] = []
    private var oneMinuteWarned = false
    private var didObserveLifecycle = false

    private init(store: PomodoroHistoryStore = .shared) {
        self.store = store
        self.settings = store.loadSettings()
        self.todayCompletedWorkCount = store.todayCompletedWorkCount()
        observeLifecycle()
        rehydrateRunningStateIfNeeded()
    }

    // MARK: - Public API

    func start() {
        guard !isRunning else {
            if isPaused { resume() }
            return
        }
        Task { await ensureNotificationAuthorization() }
        enterPhase(.work, isAutoTransition: false)
    }

    func pause() {
        guard isRunning, !isPaused, currentPhase != .idle else { return }
        isPaused = true
        tickTask?.cancel()
        tickTask = nil
        cancelScheduledNotifications()
        store.saveRunningState(nil)
    }

    func resume() {
        guard isRunning, isPaused, currentPhase != .idle else { return }
        isPaused = false
        phaseStartDate = Date().addingTimeInterval(-Double(phaseDurationSeconds - remainingSeconds))
        scheduleEndNotification()
        startTick()
        persistRunningState()
    }

    func skip() {
        guard isRunning, currentPhase != .idle else { return }
        finishPhase(naturalEnd: false)
    }

    func reset() {
        tickTask?.cancel()
        tickTask = nil
        cancelScheduledNotifications()
        currentPhase = .idle
        remainingSeconds = 0
        phaseDurationSeconds = 0
        phaseStartDate = nil
        isRunning = false
        isPaused = false
        completedWorksInCycle = 0
        oneMinuteWarned = false
        store.saveRunningState(nil)
    }

    func stop() { reset() }

    func updateSettings(_ newSettings: PomodoroSettings) {
        settings = newSettings
        store.saveSettings(newSettings)
    }

    var nextPhase: PomodoroPhase {
        switch currentPhase {
        case .idle, .shortBreak, .longBreak: return .work
        case .work:
            let nextCount = completedWorksInCycle + 1
            return (nextCount % settings.cyclesBeforeLongBreak == 0) ? .longBreak : .shortBreak
        }
    }

    // MARK: - Phase transitions

    private func enterPhase(_ phase: PomodoroPhase, isAutoTransition: Bool) {
        currentPhase = phase
        phaseDurationSeconds = settings.durationSeconds(for: phase)
        remainingSeconds = phaseDurationSeconds
        phaseStartDate = Date()
        isRunning = true
        isPaused = false
        oneMinuteWarned = false

        announcePhaseStart(phase)
        scheduleEndNotification()
        startTick()
        persistRunningState()
    }

    private func finishPhase(naturalEnd: Bool) {
        let endedPhase = currentPhase
        let startedAt = phaseStartDate ?? Date()
        let endedAt = Date()

        if naturalEnd, endedPhase == .work {
            let session = PomodoroSession(phase: .work, startDate: startedAt, endDate: endedAt, completed: true)
            store.save(session)
            todayCompletedWorkCount = store.todayCompletedWorkCount()
            completedWorksInCycle += 1
            announce("pomodoro.announce.complete".localized)
        }

        tickTask?.cancel()
        tickTask = nil
        cancelScheduledNotifications()

        let next: PomodoroPhase
        switch endedPhase {
        case .work:
            if completedWorksInCycle >= settings.cyclesBeforeLongBreak {
                completedWorksInCycle = 0
                next = .longBreak
            } else {
                next = .shortBreak
            }
        case .shortBreak, .longBreak:
            next = .work
        case .idle:
            next = .work
        }

        enterPhase(next, isAutoTransition: true)
    }

    // MARK: - Tick loop

    private func startTick() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while let self, self.isRunning, !self.isPaused {
                try? await Task.sleep(nanoseconds: NSEC_PER_SEC)
                if Task.isCancelled { break }
                self.recomputeRemaining()
                if self.remainingSeconds <= 0 {
                    self.finishPhase(naturalEnd: true)
                    break
                }
                if self.remainingSeconds == 60, !self.oneMinuteWarned {
                    self.oneMinuteWarned = true
                    self.announce("pomodoro.announce.oneMinute".localized)
                }
            }
        }
    }

    private func recomputeRemaining() {
        guard let start = phaseStartDate else { return }
        let elapsed = Int(Date().timeIntervalSince(start))
        remainingSeconds = max(0, phaseDurationSeconds - elapsed)
    }

    // MARK: - Voice announcements

    private func announcePhaseStart(_ phase: PomodoroPhase) {
        let minutes: Int
        let key: String
        switch phase {
        case .work:
            minutes = settings.workMinutes
            key = "pomodoro.announce.workStarted"
        case .shortBreak:
            minutes = settings.shortBreakMinutes
            key = "pomodoro.announce.shortBreakStarted"
        case .longBreak:
            minutes = settings.longBreakMinutes
            key = "pomodoro.announce.longBreakStarted"
        case .idle:
            return
        }
        announce(String(format: key.localized, minutes))
    }

    private func announce(_ text: String) {
        guard !LiveAIManager.shared.isRunning else {
            print("⏭️ [Pomodoro] Skipping TTS — Live AI is active")
            return
        }
        let key = APIKeyManager.shared.getAPIKey(for: .alibaba)
        tts.speak(text, apiKey: key)
    }

    // MARK: - Notifications

    private func ensureNotificationAuthorization() async {
        guard !store.hasRequestedNotificationAuth else { return }
        store.hasRequestedNotificationAuth = true
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    private func scheduleEndNotification() {
        guard remainingSeconds > 0 else { return }
        let content = UNMutableNotificationContent()
        switch currentPhase {
        case .work:
            content.title = "pomodoro.notification.workDone.title".localized
            content.body = "pomodoro.notification.workDone.body".localized
        case .shortBreak, .longBreak:
            content.title = "pomodoro.notification.breakDone.title".localized
            content.body = "pomodoro.notification.breakDone.body".localized
        case .idle:
            return
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(remainingSeconds), repeats: false)
        let identifier = "pomodoro." + UUID().uuidString
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
        scheduledNotificationIDs.append(identifier)
    }

    private func cancelScheduledNotifications() {
        guard !scheduledNotificationIDs.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: scheduledNotificationIDs)
        scheduledNotificationIDs.removeAll()
    }

    // MARK: - Lifecycle / persistence

    private func observeLifecycle() {
        guard !didObserveLifecycle else { return }
        didObserveLifecycle = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc private func handleDidBecomeActive() {
        guard isRunning, !isPaused else { return }
        recomputeRemaining()
        if remainingSeconds <= 0 {
            finishPhase(naturalEnd: true)
        } else if tickTask == nil {
            startTick()
        }
    }

    private func persistRunningState() {
        guard isRunning, !isPaused, let start = phaseStartDate, currentPhase != .idle else {
            store.saveRunningState(nil)
            return
        }
        store.saveRunningState(.init(
            phase: currentPhase,
            phaseStartDate: start,
            phaseDurationSeconds: phaseDurationSeconds,
            completedWorksInCycle: completedWorksInCycle
        ))
    }

    private func rehydrateRunningStateIfNeeded() {
        guard let state = store.loadRunningState() else { return }
        let elapsed = Int(Date().timeIntervalSince(state.phaseStartDate))
        let remaining = state.phaseDurationSeconds - elapsed
        if remaining <= 0 {
            // Phase already ended while app was killed; clear state and stay idle.
            store.saveRunningState(nil)
            return
        }
        currentPhase = state.phase
        phaseDurationSeconds = state.phaseDurationSeconds
        phaseStartDate = state.phaseStartDate
        remainingSeconds = remaining
        completedWorksInCycle = state.completedWorksInCycle
        isRunning = true
        isPaused = false
        startTick()
    }
}

// MARK: - App Intents

@available(iOS 16.0, *)
struct StartPomodoroIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Pomodoro"
    static var description = IntentDescription("Start a Pomodoro focus session")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        PomodoroManager.shared.start()
        return .result(dialog: "\("pomodoro.dialog.started".localized)")
    }
}

@available(iOS 16.0, *)
struct StopPomodoroIntent: AppIntent {
    static var title: LocalizedStringResource = "Stop Pomodoro"
    static var description = IntentDescription("Stop the current Pomodoro session")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        PomodoroManager.shared.stop()
        return .result(dialog: "\("pomodoro.dialog.stopped".localized)")
    }
}
