//
//  AddTaskView.swift
//  Dayo
//

import SwiftUI
import SwiftData

struct AddTaskView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var startTime: Date = Self.defaultStartTime()
    @State private var duration: Int = 30
    @State private var category: TaskCategory = .personal
    @State private var repeatDays: Set<Int> = []
    @State private var enableNotification: Bool = true

    private let dayLabels = ["M", "T", "W", "T", "F", "S", "S"]
    // UI order is Mon..Sun, mapped to model values (0=Sun..6=Sat)
    private let dayMapping: [Int] = [1, 2, 3, 4, 5, 6, 0]

    var body: some View {
        NavigationStack {
            Form {
                detailsSection
                scheduleSection
                repeatSection
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private var detailsSection: some View {
        Section("Task") {
            TextField("Task name", text: $title)
                .textInputAutocapitalization(.sentences)
            Picker("Category", selection: $category) {
                ForEach(TaskCategory.allCases) { cat in
                    Label {
                        Text(cat.displayName)
                    } icon: {
                        Image(systemName: cat.systemImage)
                            .foregroundStyle(cat.color)
                    }
                    .tag(cat)
                }
            }
        }
    }

    private var scheduleSection: some View {
        Section("Schedule") {
            DatePicker(
                "Start time",
                selection: $startTime,
                displayedComponents: [.hourAndMinute]
            )
            Stepper(
                value: $duration,
                in: 5...120,
                step: 5
            ) {
                HStack {
                    Text("Duration")
                    Spacer()
                    Text("\(duration) min")
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("Notify 5 min before", isOn: $enableNotification)
        }
    }

    private var repeatSection: some View {
        Section("Repeat") {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    DayToggle(
                        label: dayLabels[i],
                        isOn: repeatDays.contains(dayMapping[i]),
                        color: category.color
                    ) {
                        let weekday = dayMapping[i]
                        if repeatDays.contains(weekday) {
                            repeatDays.remove(weekday)
                        } else {
                            repeatDays.insert(weekday)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .listRowBackground(Color.clear)
        }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        guard !trimmedTitle.isEmpty else { return }

        let start = Self.combineTodayWithTime(startTime)
        let task = Task(
            title: trimmedTitle,
            startTime: start,
            duration: duration,
            category: category,
            repeatDays: Array(repeatDays).sorted()
        )
        modelContext.insert(task)
        try? modelContext.save()

        if enableNotification {
            _Concurrency.Task {
                let granted = await NotificationService.shared.requestPermission()
                if granted {
                    NotificationService.shared.scheduleNotification(for: task)
                }
            }
        }

        dismiss()
    }

    private static func defaultStartTime() -> Date {
        let calendar = Calendar.current
        let now = Date()
        var components = calendar.dateComponents([.year, .month, .day, .hour], from: now)
        components.minute = 0
        let nextHour = calendar.date(from: components) ?? now
        return calendar.date(byAdding: .hour, value: 1, to: nextHour) ?? now
    }

    private static func combineTodayWithTime(_ time: Date) -> Date {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date())
        let timeComponents = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(
            bySettingHour: timeComponents.hour ?? 0,
            minute: timeComponents.minute ?? 0,
            second: 0,
            of: day
        ) ?? day
    }
}

private struct DayToggle: View {
    let label: String
    let isOn: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(width: 36, height: 36)
                .foregroundStyle(isOn ? .white : .primary)
                .background(
                    Circle()
                        .fill(isOn ? color : Color.gray.opacity(0.15))
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Task.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    return AddTaskView()
        .modelContainer(container)
}
