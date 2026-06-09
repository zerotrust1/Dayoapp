//
//  StatsView.swift
//  Dayo
//

import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
    @Query private var tasks: [Task]

    private let calendar: Calendar = .current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCards
                    chartCard
                    categoryBreakdown
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Stats")
        }
    }

    // MARK: - Summary

    private var weekStart: Date {
        let today = calendar.startOfDay(for: Date())
        return calendar.date(byAdding: .day, value: -6, to: today) ?? today
    }

    private var weekEnd: Date {
        calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
    }

    private var completedThisWeek: Int {
        uniqueCompletedTaskCount(in: weekStart..<weekEnd)
    }

    private var tasksThisWeek: Int {
        uniqueScheduledTaskCount(in: weekStart..<weekEnd)
    }

    private var completionRateThisWeek: Double {
        guard tasksThisWeek > 0 else { return 0 }
        return Double(completedThisWeek) / Double(tasksThisWeek)
    }

    private var currentStreak: Int {
        var streak = 0
        let maxLookback = 365
        for i in 0..<maxLookback {
            guard let day = calendar.date(byAdding: .day, value: -i, to: Date()) else { break }
            let dayTasks = tasks.filter { $0.occursOn(date: day) }
            if dayTasks.isEmpty {
                if i == 0 { continue }   // today with no tasks, look at yesterday
                continue                  // skip empty days
            }
            if dayTasks.allSatisfy({ $0.isCompleted }) {
                streak += 1
            } else if i == 0 {
                // today not done yet, don't break
                continue
            } else {
                break
            }
        }
        return streak
    }

    // MARK: - Chart

    private struct DayStat: Identifiable {
        let id: Date
        let date: Date
        let completed: Int
        let total: Int
        var rate: Double { total > 0 ? Double(completed) / Double(total) : 0 }
    }

    private var weeklyData: [DayStat] {
        let today = calendar.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset -> DayStat? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let dayTasks = tasks.filter { $0.occursOn(date: day) }
            return DayStat(
                id: day,
                date: day,
                completed: dayTasks.filter { $0.isCompleted }.count,
                total: dayTasks.count
            )
        }
    }

    // MARK: - Category breakdown

    private struct CategoryStat: Identifiable {
        let id: String
        let category: TaskCategory
        let count: Int
    }

    private var categoryStats: [CategoryStat] {
        var counts: [TaskCategory: Int] = [:]
        for task in tasks {
            for offset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart),
                      task.occursOn(date: day) else { continue }
                counts[task.category, default: 0] += 1
            }
        }
        return TaskCategory.allCases.map { cat in
            CategoryStat(id: cat.rawValue, category: cat, count: counts[cat] ?? 0)
        }
    }

    // MARK: - Views

    private var summaryCards: some View {
        HStack(spacing: 12) {
            statCard(
                icon: "checkmark.circle.fill",
                iconColor: .green,
                value: "\(completedThisWeek)",
                label: "Completed this week"
            )
            statCard(
                icon: "flame.fill",
                iconColor: .orange,
                value: "\(currentStreak)",
                label: "Day streak"
            )
        }
    }

    private func statCard(icon: String, iconColor: Color, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(iconColor)
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBackground)
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Last 7 days")
                    .font(.headline)
                Spacer()
                Text("\(Int(completionRateThisWeek * 100))% complete")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Chart(weeklyData) { stat in
                BarMark(
                    x: .value("Day", stat.date, unit: .day),
                    y: .value("Rate", stat.rate)
                )
                .foregroundStyle(stat.rate >= 1.0 ? Color.green : Color.accentColor)
                .cornerRadius(6)
                .annotation(position: .top, alignment: .center, spacing: 2) {
                    if stat.total > 0 {
                        Text("\(stat.completed)/\(stat.total)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .chartYScale(domain: 0...1)
            .chartYAxis {
                AxisMarks(values: [0, 0.5, 1.0]) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let v = value.as(Double.self) {
                            Text("\(Int(v * 100))%")
                                .font(.caption2)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    if let date = value.as(Date.self) {
                        AxisValueLabel {
                            Text(date.formatted(.dateTime.weekday(.abbreviated)))
                                .font(.caption2)
                        }
                    }
                    AxisGridLine()
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var categoryBreakdown: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This week by category")
                .font(.headline)
            if categoryStats.allSatisfy({ $0.count == 0 }) {
                Text("No data yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                ForEach(categoryStats) { stat in
                    HStack(spacing: 10) {
                        Image(systemName: stat.category.systemImage)
                            .foregroundStyle(stat.category.color)
                            .frame(width: 24)
                        Text(stat.category.displayName)
                            .font(.subheadline)
                        Spacer()
                        Text("\(stat.count)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(.secondarySystemBackground))
            .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
    }

    // MARK: - Helpers

    private func uniqueScheduledTaskCount(in range: Range<Date>) -> Int {
        var uniqueIDs = Set<UUID>()
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: range.lowerBound),
                  range.contains(day) else { continue }
            for task in tasks where task.occursOn(date: day) {
                uniqueIDs.insert(task.id)
            }
        }
        return uniqueIDs.count
    }

    private func uniqueCompletedTaskCount(in range: Range<Date>) -> Int {
        var uniqueIDs = Set<UUID>()
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: range.lowerBound),
                  range.contains(day) else { continue }
            for task in tasks where task.occursOn(date: day) && task.isCompleted {
                uniqueIDs.insert(task.id)
            }
        }
        return uniqueIDs.count
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Task.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let context = container.mainContext
    let calendar = Calendar.current
    let now = Date()
    let sample = Task(
        title: "Yoga",
        startTime: now,
        duration: 30,
        category: .health,
        isCompleted: true,
        createdAt: calendar.date(byAdding: .day, value: -1, to: now) ?? now
    )
    context.insert(sample)
    return StatsView()
        .modelContainer(container)
}
