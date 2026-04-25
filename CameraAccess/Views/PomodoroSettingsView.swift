/*
 * Pomodoro Settings View
 * 番茄钟 - 工作/休息时长设置
 */

import SwiftUI

struct PomodoroSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var manager = PomodoroManager.shared

    @State private var workMinutes: Int = 25
    @State private var shortBreakMinutes: Int = 5
    @State private var longBreakMinutes: Int = 15
    @State private var cyclesBeforeLongBreak: Int = 4

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("pomodoro.settings.title".localized)) {
                    Stepper(
                        String(format: "%@: %d",
                               "pomodoro.settings.workDuration".localized, workMinutes),
                        value: $workMinutes, in: 1...120
                    )
                    Stepper(
                        String(format: "%@: %d",
                               "pomodoro.settings.shortBreakDuration".localized, shortBreakMinutes),
                        value: $shortBreakMinutes, in: 1...60
                    )
                    Stepper(
                        String(format: "%@: %d",
                               "pomodoro.settings.longBreakDuration".localized, longBreakMinutes),
                        value: $longBreakMinutes, in: 1...90
                    )
                    Stepper(
                        String(format: "%@: %d",
                               "pomodoro.settings.cyclesBeforeLongBreak".localized, cyclesBeforeLongBreak),
                        value: $cyclesBeforeLongBreak, in: 2...8
                    )
                }
            }
            .navigationTitle(Text("pomodoro.settings.title".localized))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("close".localized) { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("save".localized) {
                        manager.updateSettings(PomodoroSettings(
                            workMinutes: workMinutes,
                            shortBreakMinutes: shortBreakMinutes,
                            longBreakMinutes: longBreakMinutes,
                            cyclesBeforeLongBreak: cyclesBeforeLongBreak
                        ))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                let s = manager.settings
                workMinutes = s.workMinutes
                shortBreakMinutes = s.shortBreakMinutes
                longBreakMinutes = s.longBreakMinutes
                cyclesBeforeLongBreak = s.cyclesBeforeLongBreak
            }
        }
    }
}
