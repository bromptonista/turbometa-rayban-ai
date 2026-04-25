/*
 * Pomodoro Timer ViewModel
 * 番茄钟 - 视图层薄包装，转发到 PomodoroManager
 */

import Combine
import Foundation
import SwiftUI

@MainActor
final class PomodoroTimerViewModel: ObservableObject {
    @Published var phase: PomodoroPhase = .idle
    @Published var remainingSeconds: Int = 0
    @Published var phaseDurationSeconds: Int = 0
    @Published var isRunning: Bool = false
    @Published var isPaused: Bool = false
    @Published var todayCompletedWorkCount: Int = 0
    @Published var nextPhase: PomodoroPhase = .work

    private let manager: PomodoroManager
    private var cancellables: Set<AnyCancellable> = []

    init(manager: PomodoroManager = .shared) {
        self.manager = manager
        bind()
    }

    private func bind() {
        manager.$currentPhase.assign(to: &$phase)
        manager.$remainingSeconds.assign(to: &$remainingSeconds)
        manager.$phaseDurationSeconds.assign(to: &$phaseDurationSeconds)
        manager.$isRunning.assign(to: &$isRunning)
        manager.$isPaused.assign(to: &$isPaused)
        manager.$todayCompletedWorkCount.assign(to: &$todayCompletedWorkCount)

        // nextPhase recomputes whenever phase or settings change
        Publishers.CombineLatest(manager.$currentPhase, manager.$settings)
            .map { [manager] _, _ in manager.nextPhase }
            .receive(on: DispatchQueue.main)
            .assign(to: &$nextPhase)
    }

    var progress: Double {
        guard phaseDurationSeconds > 0 else { return 0 }
        return 1.0 - Double(remainingSeconds) / Double(phaseDurationSeconds)
    }

    var formattedCountdown: String {
        TimeInterval(remainingSeconds).formattedCountdown
    }

    func start() { manager.start() }
    func pause() { manager.pause() }
    func resume() { manager.resume() }
    func skip() { manager.skip() }
    func reset() { manager.reset() }
}
