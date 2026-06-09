//
//  TaskRowView.swift
//  Dayo
//

import SwiftUI
import SwiftData
import UIKit

struct TaskRowView: View {
    @Bindable var task: Task
    @Environment(\.modelContext) private var modelContext

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    var body: some View {
        HStack(spacing: 0) {
            categoryAccent
            content
        }
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
    }

    private var categoryAccent: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(task.category.color)
            .frame(width: 6)
            .padding(.vertical, 6)
            .padding(.leading, 6)
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 12) {
            timeBlock
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.body)
                    .fontWeight(.medium)
                    .strikethrough(task.isCompleted, color: .secondary)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: task.category.systemImage)
                        .font(.caption2)
                    Text(task.category.displayName)
                        .font(.caption)
                    Text("·")
                        .font(.caption)
                    Text("\(task.duration) min")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
                if !task.repeatDays.isEmpty {
                    HStack(spacing: 2) {
                        ForEach(0..<7, id: \.self) { i in
                            Text(weekdayLetter(for: i))
                                .font(.system(size: 9, weight: .semibold))
                                .frame(width: 14, height: 14)
                                .foregroundStyle(task.repeatDays.contains(i) ? .white : .secondary)
                                .background(
                                    Circle()
                                        .fill(task.repeatDays.contains(i) ? task.category.color : Color.gray.opacity(0.15))
                                )
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            completeButton
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 12)
    }

    private var timeBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Self.timeFormatter.string(from: task.startTime))
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(task.category.color)
            Text(Self.timeFormatter.string(from: task.endTime))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(width: 56, alignment: .leading)
    }

    private var completeButton: some View {
        Button {
            toggleCompletion()
        } label: {
            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(task.isCompleted ? .green : Color.gray.opacity(0.5))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(task.isCompleted ? "Mark incomplete" : "Mark complete")
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color(.secondarySystemBackground))
    }

    private func weekdayLetter(for index: Int) -> String {
        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        return letters[index]
    }

    private func toggleCompletion() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        task.isCompleted.toggle()
        try? modelContext.save()
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Task.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let context = container.mainContext
    let task = Task(
        title: "Morning run",
        startTime: Date(),
        duration: 30,
        category: .health,
        repeatDays: [1, 3, 5]
    )
    context.insert(task)
    return VStack(spacing: 12) {
        TaskRowView(task: task)
        TaskRowView(task: Task(
            title: "Review pull requests",
            startTime: Date(),
            duration: 45,
            category: .work,
            isCompleted: true
        ))
    }
    .padding()
    .modelContainer(container)
}
