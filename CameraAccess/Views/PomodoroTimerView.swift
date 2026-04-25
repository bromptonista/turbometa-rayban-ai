/*
 * Pomodoro Timer View
 * 番茄钟主界面 - 倒计时、阶段标签、操作按钮
 */

import SwiftUI

struct PomodoroTimerView: View {
    @StateObject private var viewModel = PomodoroTimerViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var showSettings = false
    @State private var showHistory = false

    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: AppSpacing.xl) {
                    header
                    Spacer()
                    timerRing
                    nextPhaseLabel
                    Spacer()
                    actionRow
                    todayCountChip
                        .padding(.bottom, AppSpacing.lg)
                }
                .padding(.horizontal, AppSpacing.lg)
            }
            .navigationBarHidden(true)
            .fullScreenCover(isPresented: $showSettings) {
                PomodoroSettingsView()
            }
            .fullScreenCover(isPresented: $showHistory) {
                PomodoroHistoryView()
            }
        }
    }

    // MARK: - Subviews

    private var header: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.2))
                    .clipShape(Circle())
            }
            .accessibilityLabel(Text("close".localized))

            Spacer()

            Text(viewModel.phase.localizedNameKey.localized)
                .font(AppTypography.title2)
                .foregroundColor(.white)

            Spacer()

            HStack(spacing: AppSpacing.sm) {
                iconButton(systemName: "clock.arrow.circlepath", labelKey: "pomodoro.history.title") {
                    showHistory = true
                }
                iconButton(systemName: "gearshape.fill", labelKey: "pomodoro.settings.title") {
                    showSettings = true
                }
            }
        }
        .padding(.top, AppSpacing.lg)
    }

    private func iconButton(systemName: String, labelKey: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.2))
                .clipShape(Circle())
        }
        .accessibilityLabel(Text(labelKey.localized))
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: 12)

            Circle()
                .trim(from: 0, to: max(0.001, viewModel.progress))
                .stroke(Color.white, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.5), value: viewModel.progress)

            Text(viewModel.formattedCountdown)
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .monospacedDigit()
                .accessibilityLabel(Text(accessibilityCountdownLabel))
        }
        .frame(width: 280, height: 280)
    }

    private var nextPhaseLabel: some View {
        Text(nextPhaseText)
            .font(AppTypography.callout)
            .foregroundColor(.white.opacity(0.8))
    }

    private var actionRow: some View {
        HStack(spacing: AppSpacing.md) {
            if viewModel.isRunning, !viewModel.isPaused {
                actionButton("pomodoro.action.pause", icon: "pause.fill", filled: true) {
                    viewModel.pause()
                }
            } else if viewModel.isPaused {
                actionButton("pomodoro.action.resume", icon: "play.fill", filled: true) {
                    viewModel.resume()
                }
            } else {
                actionButton("pomodoro.action.start", icon: "play.fill", filled: true) {
                    viewModel.start()
                }
            }

            actionButton("pomodoro.action.skip", icon: "forward.end.fill", filled: false) {
                viewModel.skip()
            }
            .disabled(!viewModel.isRunning)
            .opacity(viewModel.isRunning ? 1.0 : 0.5)

            actionButton("pomodoro.action.reset", icon: "arrow.counterclockwise", filled: false) {
                viewModel.reset()
            }
            .disabled(viewModel.phase == .idle)
            .opacity(viewModel.phase == .idle ? 0.5 : 1.0)
        }
    }

    private func actionButton(_ key: String, icon: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.xs) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                Text(key.localized)
                    .font(AppTypography.caption)
            }
            .foregroundColor(filled ? AppColors.leanEat : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 72)
            .background(filled ? Color.white : Color.white.opacity(0.2))
            .cornerRadius(AppCornerRadius.md)
        }
        .accessibilityLabel(Text(key.localized))
    }

    private var todayCountChip: some View {
        Text(String(format: "pomodoro.today.count".localized, viewModel.todayCompletedWorkCount))
            .font(AppTypography.subheadline)
            .foregroundColor(.white)
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .background(Color.white.opacity(0.2))
            .clipShape(Capsule())
    }

    // MARK: - Computed

    private var gradientColors: [Color] {
        switch viewModel.phase {
        case .work: return [AppColors.leanEat, Color.orange]
        case .shortBreak: return [Color.green, Color.teal]
        case .longBreak: return [Color.blue, Color.indigo]
        case .idle: return [AppColors.leanEat, Color.orange]
        }
    }

    private var nextPhaseText: String {
        let key: String
        switch viewModel.nextPhase {
        case .work: key = "pomodoro.next.work"
        case .shortBreak: key = "pomodoro.next.short"
        case .longBreak: key = "pomodoro.next.long"
        case .idle: key = "pomodoro.next.work"
        }
        return key.localized
    }

    private var accessibilityCountdownLabel: String {
        let phaseName = viewModel.phase.localizedNameKey.localized
        let minutes = viewModel.remainingSeconds / 60
        let seconds = viewModel.remainingSeconds % 60
        return "\(phaseName), \(minutes):\(String(format: "%02d", seconds))"
    }
}
