//
//  CalendarView.swift
//  Dayo
//

import SwiftUI
import SwiftData

struct CalendarView: View {
    @Query(sort: \Task.startTime) private var tasks: [Task]
    @Environment(\.modelContext) private var modelContext
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())

    private let calendar: Calendar = .current
    private let pastWeeks: Int = 4
    private let futureWeeks: Int = 8

    private var dayDates: [Date] {
        let today = calendar.startOfDay(for: Date())
        let totalDays = (pastWeeks + futureWeeks + 1) * 7
        return (0..<totalDays).compactMap { offset in
            calendar.date(byAdding: .day, value: offset - pastWeeks * 7, to: today)
        }
    }

    private var filteredTasks: [Task] {
        tasks
            .filter { $0.occursOn(date: selectedDate) }
            .sorted { $0.startTime < $1.startTime }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                weekStrip
                Divider()
                timeline
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Calendar")
        }
    }

    private var weekStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(dayDates, id: \.self) { date in
                        DayChip(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            isToday: calendar.isDateInToday(date),
                            taskCount: tasks.filter { $0.occursOn(date: date) }.count
                        )
                        .id(date)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedDate = date
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .onAppear {
                if let today = dayDates.first(where: { calendar.isDateInToday($0) }) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        proxy.scrollTo(today, anchor: .center)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var timeline: some View {
        if filteredTasks.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 64))
                    .foregroundStyle(.purple.opacity(0.6))
                Text("No tasks on this day")
                    .font(.title3.weight(.semibold))
                Text("Pick another date or add a task")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                Section {
                    ForEach(filteredTasks) { task in
                        TaskRowView(task: task)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                    .onDelete(perform: deleteTasks)
                } header: {
                    Text(selectedDate, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private func deleteTasks(at offsets: IndexSet) {
        for index in offsets {
            let task = filteredTasks[index]
            NotificationService.shared.cancelNotification(for: task)
            modelContext.delete(task)
        }
        try? modelContext.save()
    }
}

private struct DayChip: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let taskCount: Int

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    var body: some View {
        VStack(spacing: 4) {
            Text(Self.weekdayFormatter.string(from: date).uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
            Text(date.formatted(.dateTime.day()))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(isSelected ? .white : .primary)
            ZStack {
                Circle()
                    .fill(isSelected ? Color.white.opacity(0.3) : (taskCount > 0 ? Color.accentColor : Color.clear))
                    .frame(width: 6, height: 6)
            }
        }
        .frame(width: 46, height: 64)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    isSelected
                        ? Color.accentColor
                        : (isToday ? Color.accentColor.opacity(0.12) : Color(.secondarySystemBackground))
                )
        )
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
    let samples: [Task] = [
        Task(
            title: "Gym session",
            startTime: calendar.date(byAdding: .hour, value: 2, to: now) ?? now,
            duration: 60,
            category: .health
        ),
        Task(
            title: "Sprint planning",
            startTime: calendar.date(byAdding: .day, value: 1, to: now) ?? now,
            duration: 45,
            category: .work
        ),
        Task(
            title: "Call family",
            startTime: calendar.date(byAdding: .day, value: 2, to: now) ?? now,
            duration: 20,
            category: .personal
        )
    ]
    samples.forEach { context.insert($0) }
    return CalendarView()
        .modelContainer(container)
}
