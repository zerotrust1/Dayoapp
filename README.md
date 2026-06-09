# Dayo

Dayo is a native iOS daily planner that helps you organize your day with time-blocked tasks, track completions, and build consistent routines.

<img width="600" alt="Dayo Screenshots" src="https://img.shields.io/badge/iOS-17%2B-blue">

## Features

- **Today view** — See all of today's scheduled tasks at a glance, sorted by start time
- **Calendar** — Horizontal week strip with task indicators; tap any day to view its schedule
- **Time-blocked tasks** — Set a start time and duration (5–120 min) for each task
- **Recurring tasks** — Repeat on selected days of the week (M T W T F S S)
- **Reminders** — Optional local notification 5 minutes before each task
- **Stats** — Weekly completion count, day streak tracker, daily completion bar chart, category breakdown
- **Categories** — Work, Health, Personal, Learning (each with a distinct color and icon)
- **Haptic feedback** — Toggle on/off in Settings

## Tech Stack

| Layer | Technology |
|---|---|
| Language | Swift 6 |
| UI | SwiftUI |
| Persistence | SwiftData |
| Notifications | UserNotifications |
| Charts | Swift Charts |

Zero external dependencies.

## Requirements

- Xcode 15+
- iOS 17+ simulator or device

## Setup

1. Clone the repo
2. Open `Dayo.xcodeproj` in Xcode (or create a new Xcode project pointing to this folder)
3. Select an iOS 17+ simulator
4. Press **Cmd+R** to build and run

## License

MIT
