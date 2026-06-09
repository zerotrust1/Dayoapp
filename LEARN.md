# Building Dayo — A SwiftUI + SwiftData Learning Guide

A progressive, step-by-step walkthrough of the **Dayo** daily planner app. Each step is self-contained, explains the *why*, and ends with runnable code. Build it on your own first, then compare with the real files in this folder.

> **Prerequisites**
> - macOS with **Xcode 15.3+** installed
> - Basic understanding of variables, functions, and types
> - Time to play — there are about 10 steps, ~2–4 hrs total

---

## Step 0 — What is Dayo? (Big picture)

Dayo is a **daily task planner** with 4 tabs:

1. **Home** — Today's tasks in a list (mark complete, swipe to delete)
2. **Calendar** — A horizontal date strip + the tasks for the chosen day
3. **Stats** — Completion count, day streak, 7-day bar chart, category breakdown
4. **Settings** — Notification toggle, haptics, reset all data

The app is built on three Apple frameworks:

| Framework     | Used for                                                  |
|---------------|-----------------------------------------------------------|
| **SwiftUI**   | All the screens (declarative UI)                          |
| **SwiftData** | Local persistence of `Task` (like Core Data, but modern) |
| **Charts**    | The bar chart in Stats                                   |
| **UserNotifications** | Local reminders 5 min before a task starts         |

The architecture in plain English:

```
┌────────────────────────┐
│      DayoApp           │  ← @main entry point
│  (sets up SwiftData)   │
└──────────┬─────────────┘
           │
           ▼
┌────────────────────────┐
│       RootView         │  ← TabView (4 tabs)
└─┬──────┬──────┬────┬───┘
  │      │      │    │
  ▼      ▼      ▼    ▼
Home  Calendar Stats Settings
  │
  ▼
AddTaskView  (sheet from Home)
```

---

## Step 1 — Create the Xcode project

**What you'll learn:** How a SwiftUI app is wired together at the highest level.

1. Open Xcode → **File ▸ New ▸ Project ▸ iOS App**
2. Product Name: `Dayo`
3. Interface: **SwiftUI**, Language: **Swift**
4. Storage: **None** (we'll add SwiftData ourselves in Step 3)
5. Save it somewhere, then run it once. You should see a white screen with "Hello, world!".

**What Xcode made for you:**
- `DayoApp.swift` — the entry point with `@main`
- `ContentView.swift` — the first screen
- `Assets.xcassets` — images and colors
- `Info.plist` — app permissions & metadata

> 💡 In SwiftUI, you never write `main()` like in C/Java/Python. The `@main` attribute on `DayoApp` tells the system: "start the app here."

---

## Step 2 — The Task model (your first SwiftData class)

**File:** `Models/Task.swift`

**What you'll learn:** `enum`, computed properties, `Identifiable`, and the `@Model` macro that turns a class into a database row.

```swift
import Foundation
import SwiftData
import SwiftUI

// MARK: - Category

enum TaskCategory: String, Codable, CaseIterable, Identifiable {
    case work, health, personal, learning

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .work:     return .blue
        case .health:   return .green
        case .personal: return .purple
        case .learning: return .orange
        }
    }

    var systemImage: String {
        switch self {
        case .work:     return "briefcase.fill"
        case .health:   return "heart.fill"
        case .personal: return "person.fill"
        case .learning: return "book.fill"
        }
    }
}

// MARK: - Task

@Model
final class Task {
    var id: UUID
    var title: String
    var startTime: Date
    var duration: Int        // in minutes
    var categoryRaw: String  // store the raw enum value
    var repeatDays: [Int]    // 0 = Sunday … 6 = Saturday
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

    // Computed: turn the stored string back into the enum
    var category: TaskCategory {
        get { TaskCategory(rawValue: categoryRaw) ?? .personal }
        set { categoryRaw = newValue.rawValue }
    }

    // Computed: when the task ends
    var endTime: Date {
        Calendar.current.date(byAdding: .minute, value: duration, to: startTime) ?? startTime
    }

    // Does this task occur on a given calendar day?
    func occursOn(date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date) - 1  // 0...6, Sun=0
        if repeatDays.isEmpty {
            return calendar.isDate(startTime, inSameDayAs: date)
        }
        return repeatDays.contains(weekday)
    }
}
```

**Key concepts to absorb:**

- `@Model` — a *macro* (code that writes code) that adds persistence, observation, and `Identifiable` conformance to your class. You get a SQLite-backed object for free.
- **`enum` with raw values** — A great way to model a fixed set of options. `String` raw values mean the enum is `Codable` (can be saved) by default.
- **Computed properties** (`var category`, `var endTime`) — Look like stored properties, but recalculate every time. No `()` to call them.
- **`@Model` and enums** — SwiftData can't persist arbitrary enums directly, so we store `categoryRaw: String` and expose a computed `category` that wraps it.
- **`func occursOn(date:)`** — Pure function: same input → same output. No side effects. Easy to test in your head.

**Build & run.** Nothing visible yet (no views use the model). That's expected.

---

## Step 3 — The App entry point + TabView

**File:** `DayoApp.swift`

**What you'll learn:** `ModelContainer` (the SwiftData "database connection"), `WindowGroup`, `TabView`, and the `@main` boot sequence.

```swift
import SwiftUI
import SwiftData
import UserNotifications

@main
struct DayoApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Task.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            CalendarView()
                .tabItem { Label("Calendar", systemImage: "calendar") }
            StatsView()
                .tabItem { Label("Stats", systemImage: "chart.bar.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(.accentColor)
    }
}

@MainActor
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
```

**Key concepts:**

- `@main` — Boot marker. Replaces `main.swift`.
- `ModelContainer(for: Task.self)` — A typed "database connection". Pass it to views with `.modelContainer(...)`.
- `Scene` and `WindowGroup` — SwiftUI's way of saying "an iPhone app has one window, here's what goes in it."
- `TabView` — Top-level navigation between the 4 main screens.
- `tabItem { Label(...) }` — The label under each tab icon. `Label` is a special view that pairs an icon with text.
- `@MainActor` — Guarantees this class only runs on the main thread. UI code must.
- `static let shared` — A classic **singleton** pattern: one global instance.

**You'll get errors** because `HomeView`, `CalendarView`, `StatsView`, `SettingsView` don't exist yet. Create empty stubs:

```swift
// In Views/HomeView.swift
import SwiftUI
struct HomeView: View { var body: some View { Text("Home") } }
```

Do the same for the other three.

---

## Step 4 — Reading tasks with `@Query`

**File:** `Views/HomeView.swift`

**What you'll learn:** The reactive `@Query` property wrapper, the `@Environment` for the model context, `@State` for local view state, and how to show an empty state vs. a list.

```swift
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
                    Button { showingAddTask = true } label: {
                        Image(systemName: "plus")
                            .font(.title3.weight(.semibold))
                    }
                    .accessibilityLabel("Add task")
                }
            }
            .sheet(isPresented: $showingAddTask) {
                AddTaskView()   // we'll build this in Step 5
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
                .font(.subheadline).fontWeight(.medium)
                .foregroundStyle(.secondary)
            Text(Date(), format: .dateTime.month(.wide).day().year())
                .font(.title2.weight(.bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20).padding(.top, 4)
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
                    TaskRowView(task: task)  // we'll build this in Step 6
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
```

**Key concepts:**

- `@Query(sort: \Task.startTime)` — **A live, sorted, observable array of tasks.** When you add/delete a task, the view re-renders automatically. This is the killer feature of SwiftData + SwiftUI.
- `@Environment(\.modelContext)` — The "context" is your session with the database. You need it to insert, delete, save.
- `@State private var showingAddTask = false` — Local view state. The `$` prefix makes a *binding* so the sheet can flip it.
- **`.sheet(isPresented:)`** — Modal screen that slides up.
- **`.toolbar { ToolbarItem(...) }`** — Adds items to the navigation bar.
- **`@ViewBuilder`** — A function that returns `some View` can use `@ViewBuilder` to return different *types* of views in `if`/`else` branches.
- **`.listRowBackground`, `.listRowSeparator`, `.listRowInsets`** — Tame the default `List` chrome to match your design.
- **`.onDelete(perform:)`** — Attaches the standard swipe-to-delete gesture.

> 💡 The `dateHeader` is a **computed property** that returns a `View`. Splitting big bodies into named pieces (`dateHeader`, `emptyState`, `taskList`) is one of the best readability habits in SwiftUI.

---

## Step 5 — The Add Task form

**File:** `Views/AddTaskView.swift`

**What you'll learn:** `Form` + `Section`, `TextField` with two-way binding, `Picker`, `DatePicker`, `Stepper`, `Toggle`, building a custom view (`DayToggle`), and saving to SwiftData.

```swift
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
    // Mon=1, Tue=2, …, Sat=6, Sun=0 in our model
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
            DatePicker("Start time", selection: $startTime, displayedComponents: [.hourAndMinute])
            Stepper(value: $duration, in: 5...120, step: 5) {
                HStack {
                    Text("Duration")
                    Spacer()
                    Text("\(duration) min").foregroundStyle(.secondary)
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
            Task {
                let granted = await NotificationService.shared.requestPermission()
                if granted {
                    NotificationService.shared.scheduleNotification(for: task)
                }
            }
        }

        dismiss()
    }

    // Round "now" up to the next whole hour + 1h
    private static func defaultStartTime() -> Date {
        let calendar = Calendar.current
        let now = Date()
        var components = calendar.dateComponents([.year, .month, .day, .hour], from: now)
        components.minute = 0
        let nextHour = calendar.date(from: components) ?? now
        return calendar.date(byAdding: .hour, value: 1, to: nextHour) ?? now
    }

    // Take the time portion of `time` and apply it to today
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
                .background(Circle().fill(isOn ? color : Color.gray.opacity(0.15)))
        }
        .buttonStyle(.plain)
    }
}
```

**Key concepts:**

- **`$title`, `$startTime`, …** — `$` projects a `@State` *value* into a *binding*. Form controls (`TextField`, `Picker`, `Toggle`, `Stepper`) require bindings to write back.
- **`Section("Title") { ... }`** — Adds a labeled, separated section in a `Form`.
- **`Picker` with `ForEach(TaskCategory.allCases)`** — Because the enum is `Identifiable` and `CaseIterable`, this loop is type-safe.
- **`.tag(cat)`** — Required when picking non-hashable values, like enums.
- **Closure as an action** — `DayToggle` takes a `() -> Void` so the parent decides what tapping does. This is the SwiftUI equivalent of an event handler.
- **`Task { ... }`** — A "task" is a unit of async work. `await NotificationService.shared.requestPermission()` would block the UI; `Task` runs it in the background.
- **`modelContext.insert(task)` + `try? modelContext.save()`** — Insert the row, then commit the transaction. (SwiftData also auto-saves periodically, but explicit saves feel more like SQL.)

---

## Step 6 — The Task Row card

**File:** `Views/TaskRowView.swift`

**What you'll learn:** `@Bindable`, custom view layout with `HStack`/`VStack`, modifiers like `.background`, `.clipShape`, `.shadow`, plus `UIImpactFeedbackGenerator` for haptics.

```swift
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
            .padding(.vertical, 6).padding(.leading, 6)
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 12) {
            timeBlock
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.body).fontWeight(.medium)
                    .strikethrough(task.isCompleted, color: .secondary)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: task.category.systemImage).font(.caption2)
                    Text(task.category.displayName).font(.caption)
                    Text("·").font(.caption)
                    Text("\(task.duration) min").font(.caption)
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
                                    Circle().fill(
                                        task.repeatDays.contains(i)
                                            ? task.category.color
                                            : Color.gray.opacity(0.15)
                                    )
                                )
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            completeButton
        }
        .padding(.vertical, 12).padding(.horizontal, 12)
    }

    private var timeBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Self.timeFormatter.string(from: task.startTime))
                .font(.subheadline).fontWeight(.semibold)
                .foregroundStyle(task.category.color)
            Text(Self.timeFormatter.string(from: task.endTime))
                .font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 56, alignment: .leading)
    }

    private var completeButton: some View {
        Button { toggleCompletion() } label: {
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
        ["S", "M", "T", "W", "T", "F", "S"][index]
    }

    private func toggleCompletion() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        task.isCompleted.toggle()
        try? modelContext.save()
    }
}
```

**Key concepts:**

- **`@Bindable var task: Task`** — Lets this view react to changes in *this specific* `task` (e.g. when the user toggles `isCompleted`).
- **`.strikethrough(task.isCompleted, color: .secondary)`** — A modifier that takes a Bool. SwiftUI is full of these "Bool-accepting modifiers".
- **`.contentTransition(.symbolEffect(.replace))`** — Smooth cross-fade between SF Symbols (the "circle" → "checkmark.circle.fill" animation).
- **`.symbolRenderingMode(.hierarchical)`** — Renders the SF Symbol with a soft, layered look.
- **`UIImpactFeedbackGenerator`** — A `UIKit` class (used from SwiftUI via `import UIKit`) that triggers a tap-vibration. `prepare()` warms the motor so the tap feels instant.
- **Static formatter** — `private static let timeFormatter` makes the formatter once and reuses it. Formatters are *expensive* to create.

---

## Step 7 — The Calendar tab

**File:** `Views/CalendarView.swift`

**What you'll learn:** Building a horizontal date strip with a custom `DayChip`, `ScrollViewReader` for auto-scrolling, and a list filtered by the selected date.

```swift
import SwiftUI
import SwiftData

struct CalendarView: View {
    @Query(sort: \Task.startTime) private var tasks: [Task]
    @Environment(\.modelContext) private var modelContext
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())

    private let calendar: Calendar = .current
    private let pastWeeks: Int = 4
    private let futureWeeks: Int = 8

    // 4 weeks ago … 8 weeks ahead, as 7-day blocks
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
                .padding(.horizontal, 16).padding(.vertical, 12)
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
                Text("No tasks on this day").font(.title3.weight(.semibold))
                Text("Pick another date or add a task")
                    .font(.subheadline).foregroundStyle(.secondary)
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
                    .fill(
                        isSelected
                            ? Color.white.opacity(0.3)
                            : (taskCount > 0 ? Color.accentColor : Color.clear)
                    )
                    .frame(width: 6, height: 6)
            }
        }
        .frame(width: 46, height: 64)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    isSelected
                        ? Color.accentColor
                        : (isToday
                            ? Color.accentColor.opacity(0.12)
                            : Color(.secondarySystemBackground))
                )
        )
    }
}
```

**Key concepts:**

- **`ScrollViewReader` + `proxy.scrollTo(...)`** — Lets you programmatically scroll a `ScrollView` to a known ID.
- **`DispatchQueue.main.asyncAfter(deadline: .now() + 0.05)`** — A small delay so the `ScrollView` has time to lay out before we ask it to scroll.
- **`withAnimation { ... }`** — Wraps a state change so SwiftUI animates the difference.
- **Conditional styling with ternaries** — `isSelected ? .white : .primary` — common SwiftUI pattern for adaptive colors.
- **`.id(date)`** — Tags a view with a stable identity for `scrollTo`.

---

## Step 8 — The Stats tab

**File:** `Views/StatsView.swift`

**What you'll learn:** The **Charts** framework, computing aggregations, the `currentStreak` algorithm, and "summary card" layout.

```swift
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

    // MARK: - Date helpers

    private var weekStart: Date {
        let today = calendar.startOfDay(for: Date())
        return calendar.date(byAdding: .day, value: -6, to: today) ?? today
    }

    private var weekEnd: Date {
        calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
    }

    // MARK: - Aggregations

    private var completedThisWeek: Int { uniqueCompletedTaskCount(in: weekStart..<weekEnd) }
    private var tasksThisWeek: Int     { uniqueScheduledTaskCount(in: weekStart..<weekEnd) }
    private var completionRateThisWeek: Double {
        guard tasksThisWeek > 0 else { return 0 }
        return Double(completedThisWeek) / Double(tasksThisWeek)
    }

    private var currentStreak: Int {
        var streak = 0
        for i in 0..<365 {
            guard let day = calendar.date(byAdding: .day, value: -i, to: Date()) else { break }
            let dayTasks = tasks.filter { $0.occursOn(date: day) }
            if dayTasks.isEmpty {
                if i == 0 { continue }   // today empty → look at yesterday
                continue                  // skip past empty days
            }
            if dayTasks.allSatisfy({ $0.isCompleted }) {
                streak += 1
            } else if i == 0 {
                continue                  // today incomplete, don't break yet
            } else {
                break
            }
        }
        return streak
    }

    // MARK: - Chart data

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

    // MARK: - Category stats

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

    // MARK: - UI

    private var summaryCards: some View {
        HStack(spacing: 12) {
            statCard(icon: "checkmark.circle.fill", iconColor: .green,
                     value: "\(completedThisWeek)", label: "Completed this week")
            statCard(icon: "flame.fill", iconColor: .orange,
                     value: "\(currentStreak)", label: "Day streak")
        }
    }

    private func statCard(icon: String, iconColor: Color, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.title2).foregroundStyle(iconColor)
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBackground)
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Last 7 days").font(.headline)
                Spacer()
                Text("\(Int(completionRateThisWeek * 100))% complete")
                    .font(.caption).foregroundStyle(.secondary)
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
                            Text("\(Int(v * 100))%").font(.caption2)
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
            Text("This week by category").font(.headline)
            if categoryStats.allSatisfy({ $0.count == 0 }) {
                Text("No data yet")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                ForEach(categoryStats) { stat in
                    HStack(spacing: 10) {
                        Image(systemName: stat.category.systemImage)
                            .foregroundStyle(stat.category.color)
                            .frame(width: 24)
                        Text(stat.category.displayName).font(.subheadline)
                        Spacer()
                        Text("\(stat.count)").font(.subheadline.weight(.semibold))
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

    // MARK: - De-duplicated counts (repeating tasks shouldn't inflate the count)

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
```

**Key concepts:**

- **`Chart(weeklyData) { stat in BarMark(...) }`** — A declarative bar chart. The closure is called for each data point.
- **`.chartYScale(domain: 0...1)`** — Bars always go 0–100%, no matter the data.
- **`.chartYAxis { AxisMarks(...) }`** — Customize the Y-axis ticks and labels.
- **`.contentTransition(.numericText())`** — Animates number changes with a rolling counter effect.
- **De-duplication with `Set<UUID>`** — A repeating task (e.g. "Daily meditation") would otherwise be counted 7 times for the week. We use a `Set` of unique IDs to count each task only once.
- **The streak algorithm** — Walk backward day-by-day, incrementing the streak for each fully-complete day, stopping at the first incomplete day. Special-cased for "today" (don't break if today isn't done yet).

---

## Step 9 — The Settings tab

**File:** `Views/SettingsView.swift`

**What you'll learn:** `@AppStorage` for persistent user preferences, `.alert` for confirmations, async/await for checking notification authorization, and `LabeledContent` for two-column rows.

```swift
import SwiftUI
import SwiftData
import UserNotifications

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("notificationsEnabled") private var notificationsEnabled: Bool = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled: Bool = true

    @State private var notificationStatus: String = "Loading…"
    @State private var showingResetAlert: Bool = false
    @State private var showingResetSuccess: Bool = false

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        NavigationStack {
            Form {
                notificationsSection
                preferencesSection
                dataSection
                aboutSection
            }
            .navigationTitle("Settings")
            .task {
                await refreshNotificationStatus()
                await syncToggleWithSystem()
            }
            .alert("Reset all data?", isPresented: $showingResetAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) { resetAllData() }
            } message: {
                Text("All tasks will be permanently deleted and pending notifications will be cancelled. This cannot be undone.")
            }
            .alert("All data cleared", isPresented: $showingResetSuccess) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your task list is now empty.")
            }
        }
    }

    // MARK: - Sections

    private var notificationsSection: some View {
        Section {
            Toggle("Enable notifications", isOn: $notificationsEnabled)
                .onChange(of: notificationsEnabled) { _, newValue in
                    handleToggle(newValue)
                }
            LabeledContent("Status", value: notificationStatus)
                .foregroundStyle(notificationStatus.contains("Denied") ? .red : .secondary)
        } header: {
            Text("Notifications")
        } footer: {
            Text("Dayo will remind you 5 minutes before each task starts.")
        }
    }

    private var preferencesSection: some View {
        Section("Preferences") {
            Toggle("Haptic feedback", isOn: $hapticsEnabled)
        }
    }

    private var dataSection: some View {
        Section("Data") {
            Button(role: .destructive) { showingResetAlert = true } label: {
                Label("Reset all data", systemImage: "trash")
            }
        }
    }

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: appVersion)
            LabeledContent("Build", value: buildNumber)
            LabeledContent("Made with", value: "SwiftUI · SwiftData")
        }
    }

    // MARK: - Actions

    private func handleToggle(_ enabled: Bool) {
        if enabled {
            Task {
                let granted = await NotificationService.shared.requestPermission()
                if !granted { notificationsEnabled = false }
                await refreshNotificationStatus()
            }
        }
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await NotificationService.shared.authorizationStatusString()
    }

    private func syncToggleWithSystem() async {
        let status = await NotificationService.shared.currentAuthorizationStatus()
        let allowed = (status == .authorized || status == .provisional || status == .ephemeral)
        if notificationsEnabled != allowed { notificationsEnabled = allowed }
    }

    private func resetAllData() {
        let descriptor = FetchDescriptor<Task>()
        if let existing = try? modelContext.fetch(descriptor) {
            for task in existing {
                NotificationService.shared.cancelNotification(for: task)
                modelContext.delete(task)
            }
            try? modelContext.save()
        }
        NotificationService.shared.cancelAllNotifications()
        showingResetSuccess = true
    }
}
```

**Key concepts:**

- **`@AppStorage("key")`** — Persistent Bool/String/Int bound to `UserDefaults`. Survives app restarts.
- **`.task { ... }`** — Runs an async closure when the view appears; cancels when it disappears.
- **`.onChange(of: notificationsEnabled) { _, newValue in ... }`** — Fires when the bound value changes. The two-parameter form is iOS 17+ (old value + new value).
- **`FetchDescriptor<Task>()`** — A query description. `modelContext.fetch(descriptor)` returns matching tasks. Useful for "delete everything" operations.
- **`LabeledContent("Title", value: text)`** — A two-column row in a Form. The `Label` aligns nicely on the leading edge.
- **`.alert(_:isPresented:actions:message:)`** — Confirmation dialog. `role: .destructive` makes the action red.

---

## Step 10 — The Notification Service

**File:** `Services/NotificationService.swift`

**What you'll learn:** The Singleton pattern, requesting notification authorization, scheduling with `UNCalendarNotificationTrigger`, and cancellation.

```swift
import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()
    private init() {}

    @discardableResult
    func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func currentAuthorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func authorizationStatusString() async -> String {
        switch await currentAuthorizationStatus() {
        case .authorized:   return "Allowed"
        case .denied:       return "Denied — enable in Settings"
        case .notDetermined: return "Not requested"
        case .provisional:  return "Provisional"
        case .ephemeral:    return "Ephemeral"
        @unknown default:   return "Unknown"
        }
    }

    func scheduleNotification(for task: Task) {
        let content = UNMutableNotificationContent()
        content.title = task.title
        content.body = "Starts in 5 minutes"
        content.sound = .default
        content.categoryIdentifier = "DAYO_TASK"

        // Fire 5 minutes before the start
        guard let fireDate = Calendar.current.date(byAdding: .minute, value: -5, to: task.startTime),
              fireDate > Date() else { return }

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: task.id.uuidString,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    func cancelNotification(for task: Task) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [task.id.uuidString])
    }

    func cancelAllNotifications() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func rescheduleAllNotifications(for tasks: [Task]) {
        cancelAllNotifications()
        for task in tasks { scheduleNotification(for: task) }
    }
}
```

**Key concepts:**

- **Singleton** — `static let shared` + `private init()`. There is exactly one instance; everyone calls `NotificationService.shared`.
- **`@discardableResult`** — Lets the caller ignore the returned `Bool` (most do).
- **`UNUserNotificationCenter`** — iOS's central API for local + push notifications.
- **`UNCalendarNotificationTrigger`** — Schedules for an absolute date.
- **Identifying notifications by `task.id.uuidString`** — When you delete a task, the same ID lets you cancel its notification.

> ⚠️ Notifications require permission. The first time you call `requestAuthorization`, iOS shows a system prompt. Until the user grants, scheduling silently fails — that's why we always check the granted result before scheduling.

---

## Where to go from here

1. **Add a widget** — Use `WidgetKit` to show today's tasks on the home screen.
2. **iCloud sync** — SwiftData supports `ModelConfiguration(cloudKitDatabase: .private("iCloud.Dayo"))` out of the box.
3. **Siri / Shortcuts** — Expose "add a task" as a Shortcut via `App Intents`.
4. **Tests** — Move pure functions like `Task.occursOn(date:)` into a test target.
5. **Themes** — Replace hardcoded colors with a `Theme` struct that reads from `@AppStorage`.

## Cheat sheet — what each SwiftUI tool does

| Tool | What it does |
|------|--------------|
| `View` | The base protocol for everything you see |
| `@State` | Local view state (value type) |
| `@Binding` / `$` | Two-way reference to someone else's state |
| `@Environment` | Read a value the system provides (color scheme, model context, …) |
| `@Query` | Live, sorted, filtered array of SwiftData models |
| `@Bindable` | Two-way binding to an `@Observable` or `@Model` object |
| `@AppStorage` | Bool/Int/String persisted in `UserDefaults` |
| `NavigationStack` | Push/pop screens |
| `TabView` | Top-level tab navigation |
| `.sheet(isPresented:)` | Modal screen |
| `.alert(_:isPresented:)` | Confirmation dialog |
| `Form { Section { … } }` | iOS-styled settings list |
| `LazyVGrid` / `LazyHStack` | Lazy collection views |
| `Chart { BarMark(...) }` | Declarative charts |
| `Task { await … }` | Async work that doesn't block the UI |

Good luck — and have fun rebuilding Dayo from scratch. The fastest way to learn is to break things on purpose and then fix them.
