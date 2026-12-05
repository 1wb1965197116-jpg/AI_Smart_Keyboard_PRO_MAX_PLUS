import SwiftUI
import EventKit

struct CalendarSyncView: View {
    @StateObject private var manager = CalendarSyncManager()
    @State private var showingAddEvent = false

    var body: some View {
        NavigationStack {
            List {
                Section("Apple Calendar connection") {
                    HStack {
                        Image(systemName: "calendar")
                            .font(.title2)
                            .foregroundStyle(.indigo)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Connection status")
                                .font(.headline)
                            Text(manager.statusDescription)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Circle()
                            .fill(manager.hasFullAccess || manager.canAddEvents ? .green : .gray)
                            .frame(width: 10, height: 10)
                    }

                    Button {
                        Task { await manager.requestFullCalendarAccess() }
                    } label: {
                        Label("Connect Apple Calendar (Full Access)", systemImage: "calendar.badge.checkmark")
                    }

                    Button {
                        Task { await manager.requestAddOnlyAccess() }
                    } label: {
                        Label("Allow Adding Events Only", systemImage: "calendar.badge.plus")
                    }

                    Button {
                        manager.loadUpcomingEvents()
                    } label: {
                        Label("Synchronize Now", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(!manager.hasFullAccess)
                }

                Section("Upcoming events") {
                    if manager.hasFullAccess {
                        if manager.isLoading {
                            ProgressView("Loading calendar…")
                        } else if manager.events.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "calendar")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                                Text("No upcoming events")
                                    .font(.headline)
                                Text("No events were found in the next 12 months.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                        } else {
                            ForEach(manager.events, id: \.eventIdentifier) { event in
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(event.title ?? "Untitled event")
                                        .font(.headline)
                                    Text(event.startDate.formatted(date: .abbreviated, time: .shortened))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    if let calendarTitle = event.calendar?.title {
                                        Text(calendarTitle)
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    } else {
                        Text("Full access is required to display existing calendar events. Add-only access does not allow the app to read your calendar.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Add an event") {
                    Button {
                        showingAddEvent = true
                    } label: {
                        Label("Create an Apple Calendar Event", systemImage: "plus.circle")
                    }
                    .disabled(!manager.canAddEvents)
                }

                if let message = manager.message {
                    Section("Status message") {
                        Text(message)
                            .font(.footnote)
                    }
                }

                Section("Your privacy") {
                    Text("Calendar access is requested only after you tap one of the connection buttons. Full access is used to show upcoming events. Add-only access can save events you approve but cannot read existing events. You can change permission at any time in iPhone Settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Calendar Sync")
            .sheet(isPresented: $showingAddEvent) {
                AddCalendarEventView(manager: manager)
            }
            .onAppear {
                manager.refreshAuthorizationStatus()
                if manager.hasFullAccess {
                    manager.loadUpcomingEvents()
                }
            }
        }
    }
}

private struct AddCalendarEventView: View {
    @ObservedObject var manager: CalendarSyncManager
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                TextField("Event title", text: $title)
                DatePicker("Date and time", selection: $date)
            }
            .navigationTitle("New Calendar Event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        manager.addEvent(title: title.trimmingCharacters(in: .whitespacesAndNewlines), date: date)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
