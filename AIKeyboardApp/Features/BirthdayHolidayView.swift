import SwiftUI

struct BirthdayHolidayView: View {
    @StateObject private var manager = OccasionManager()
    @State private var title = ""
    @State private var date = Date()
    @State private var category = "Birthday"
    @State private var contactImportStatus: String?
    @State private var isImportingContacts = false
    @State private var holidayImportStatus: String?

    private let categories = ["Birthday", "Anniversary", "Holiday", "Graduation", "Reunion", "Custom occasion"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Add a birthday or occasion") {
                    TextField("Person's name or occasion", text: $title)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    Picker("Type", selection: $category) {
                        ForEach(categories, id: \.self) { value in
                            Text(value)
                        }
                    }
                    Button {
                        manager.add(title: title, date: date, category: category)
                        title = ""
                    } label: {
                        Label("Save Occasion", systemImage: "plus.circle.fill")
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Import birthdays from iPhone Contacts") {
                    Button {
                        Task {
                            isImportingContacts = true
                            contactImportStatus = nil
                            defer { isImportingContacts = false }
                            do {
                                let count = try await manager.importContactBirthdays()
                                contactImportStatus = count == 0
                                    ? "No new birthdays found. Previously imported contacts are not duplicated."
                                    : "Imported \(count) birthday(s)."
                            } catch {
                                contactImportStatus = error.localizedDescription
                            }
                        }
                    } label: {
                        HStack {
                            Label("Import Contact Birthdays", systemImage: "person.crop.circle.badge.plus")
                            Spacer()
                            if isImportingContacts { ProgressView() }
                        }
                    }
                    .disabled(isImportingContacts)

                    Text("You choose whether to grant Contacts access. Only contact names and birthday month/day are copied into this app's local occasion list. The app does not upload your contacts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if let contactImportStatus {
                        Text(contactImportStatus)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Add common U.S. holidays") {
                    Button {
                        let count = manager.addCommonUSHolidays()
                        holidayImportStatus = count == 0
                            ? "Common U.S. holidays are already saved."
                            : "Added \(count) holidays for this year. Annual reminders are scheduled."
                    } label: {
                        Label("Add U.S. Holidays", systemImage: "calendar.badge.plus")
                    }

                    Text("Adds common U.S. federal and popular dates, including Easter, Mother's Day, Father's Day, New Year's Day, Memorial Day, Juneteenth, Independence Day, Thanksgiving, and Christmas. You can add other holidays manually.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if let holidayImportStatus {
                        Text(holidayImportStatus)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Annual reminders") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Notification permission")
                            Text(manager.notificationStatus)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Enable") {
                            Task { await manager.requestReminderPermission() }
                        }
                        .buttonStyle(.bordered)
                    }
                    Text("When notifications are allowed, the app schedules yearly reminders at 9:00 AM: one week before, one day before, and on the occasion date.")
                    Text("iPhone limits pending local notifications. The app maintains reminders for the 21 nearest saved occasions and refreshes the list as dates move forward.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Saved occasions") {
                    if manager.occasions.isEmpty {
                        Text("No birthdays or occasions saved yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(manager.occasions) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(item.title).font(.headline)
                                Text("\(item.category) • \(item.date.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                NavigationLink {
                                    OccasionGreetingView(occasion: item)
                                } label: {
                                    Label("Create greeting", systemImage: "sparkles")
                                        .font(.subheadline)
                                }
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    manager.delete(item)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Birthdays & Holidays")
            .onAppear { manager.refreshNotificationStatus() }
        }
    }
}
