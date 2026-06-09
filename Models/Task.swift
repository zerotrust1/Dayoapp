//
//  Task.swift
//  Dayo
//

import Foundation
import SwiftData
import SwiftUI

enum TaskCategory: String, Codable, CaseIterable, Identifiable {
    case work
    case health
    case personal
    case learning

    var id: String { rawValue }

    var displayName: String {
        rawValue.capitalized
    }

    var color: Color {
        switch self {
        case .work: return .blue
        case .health: return .green
        case .personal: return .purple
        case .learning: return .orange
        }
    }

    var systemImage: String {
        switch self {
        case .work: return "briefcase.fill"
        case .health: return "heart.fill"
        case .personal: return "person.fill"
        case .learning: return "book.fill"
        }
    }
}

@Model
final class Task {
    var id: UUID
    var title: String
    var startTime: Date
    var duration: Int
    var categoryRaw: String
    var repeatDays: [Int]
    var isCompleted: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        startTime: Date,
        duration: Int,
        category: TaskCategory,
        repeatDays: [Int] = [],
        isCompleted: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.duration = duration
        self.categoryRaw = category.rawValue
        self.repeatDays = repeatDays
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }

    var category: TaskCategory {
        get { TaskCategory(rawValue: categoryRaw) ?? .personal }
        set { categoryRaw = newValue.rawValue }
    }

    var endTime: Date {
        Calendar.current.date(byAdding: .minute, value: duration, to: startTime) ?? startTime
    }

    func occursOn(date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date) - 1
        if repeatDays.isEmpty {
            return calendar.isDate(startTime, inSameDayAs: date)
        }
        return repeatDays.contains(weekday)
    }
}
