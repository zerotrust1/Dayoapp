//
//  SettingsView.swift
//  Dayo
//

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
                Button("Reset", role: .destructive) {
                    resetAllData()
                }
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
            Button(role: .destructive) {
                showingResetAlert = true
            } label: {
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
            _Concurrency.Task {
                let granted = await NotificationService.shared.requestPermission()
                if !granted {
                    notificationsEnabled = false
                }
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
        if notificationsEnabled != allowed {
            notificationsEnabled = allowed
        }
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

#Preview {
    let container = try! ModelContainer(
        for: Task.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    return SettingsView()
        .modelContainer(container)
}
