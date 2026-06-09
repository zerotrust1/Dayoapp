//
//  HomeView.swift
//  Dayo
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \Task.startTime) private var allTasks: [Task]
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddTask = false

    private var todayTasks: [Task] {
        let now = Date()
        return allTasks
            .filter { $0.occursOn(date: now) }
            .sorted { $0.startTime < $1.startTime }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()
                content
            }
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddTask = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.title3.weight(.semibold))
                    }
                    .accessibilityLabel("Add task")
                }
            }
            .sheet(isPresented: $showingAddTask) {
                AddTaskView()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if todayTasks.isEmpty {
            emptyState
        } else {
            taskList
        }
    }

    private var dateHeader: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Date(), format: .dateTime.weekday(.wide))
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
            Text(Date(), format: .dateTime.month(.wide).day().year())
                .font(.title2.weight(.bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            dateHeader
            Spacer()
            VStack(spacing: 14) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.orange.opacity(0.75))
                Text("Nothing scheduled")
                    .font(.title3.weight(.semibold))
                Text("Tap the + button to plan your day")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding()
    }

    private var taskList: some View {
        VStack(spacing: 0) {
            dateHeader
                .padding(.bottom, 12)
            List {
                ForEach(todayTasks) { task in
                    TaskRowView(task: task)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                }
                .onDelete(perform: deleteTasks)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private func deleteTasks(at offsets: IndexSet) {
        for index in offsets {
            let task = todayTasks[index]
            NotificationService.shared.cancelNotification(for: task)
            modelContext.delete(task)
        }
        try? modelContext.save()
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
            title: "Morning meditation",
            startTime: calendar.date(byAdding: .hour, value: 1, to: now) ?? now,
            duration: 15,
            category: .health,
            repeatDays: [0, 1, 2, 3, 4, 5, 6]
        ),
        Task(
            title: "Deep work — design review",
            startTime: calendar.date(byAdding: .hour, value: 3, to: now) ?? now,
            duration: 90,
            category: .work,
            isCompleted: true
        ),
        Task(
            title: "Read 20 pages",
            startTime: calendar.date(byAdding: .hour, value: 6, to: now) ?? now,
            duration: 30,
            category: .learning
        )
    ]
    samples.forEach { context.insert($0) }
    return HomeView()
        .modelContainer(container)
}
