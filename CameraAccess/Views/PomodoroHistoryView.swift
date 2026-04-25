/*
 * Pomodoro History View
 * 番茄钟 - 按日期分组的历史记录
 */

import SwiftUI

struct PomodoroHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var grouped: [(day: Date, sessions: [PomodoroSession])] = []
    @State private var todayCount: Int = 0

    var body: some View {
        NavigationView {
            Group {
                if grouped.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle(Text("pomodoro.history.title".localized))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("close".localized) { dismiss() }
                }
            }
            .onAppear(perform: load)
        }
    }

    private var list: some View {
        List {
            Section {
                Text(String(format: "pomodoro.today.count".localized, todayCount))
                    .font(AppTypography.headline)
            }

            ForEach(grouped, id: \.day) { group in
                Section(header: Text(headerText(for: group.day))) {
                    ForEach(group.sessions) { session in
                        row(for: session)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: AppSpacing.md) {
            Image(systemName: "clock.badge.questionmark")
                .font(.system(size: 48))
                .foregroundColor(AppColors.textTertiary)
            Text("pomodoro.history.empty".localized)
                .font(AppTypography.body)
                .foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(for session: PomodoroSession) -> some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(AppColors.leanEat)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.phase.localizedNameKey.localized)
                    .font(AppTypography.body)
                Text(timeRangeText(for: session))
                    .font(AppTypography.caption)
                    .foregroundColor(AppColors.textSecondary)
            }
            Spacer()
            Text("\(session.durationSeconds / 60)m")
                .font(AppTypography.subheadline)
                .foregroundColor(AppColors.textSecondary)
        }
    }

    private func load() {
        let store = PomodoroHistoryStore.shared
        todayCount = store.todayCompletedWorkCount()

        let cal = Calendar.current
        let dict = Dictionary(grouping: store.loadAll().sorted(by: { $0.startDate > $1.startDate })) { session in
            cal.startOfDay(for: session.startDate)
        }
        grouped = dict
            .map { (day: $0.key, sessions: $0.value) }
            .sorted { $0.day > $1.day }
    }

    private func headerText(for day: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: day)
    }

    private func timeRangeText(for session: PomodoroSession) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: session.startDate)) – \(formatter.string(from: session.endDate))"
    }
}
