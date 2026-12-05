import Foundation
import UserNotifications
import Combine
import Contacts

struct OccasionItem: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var date: Date
    var category: String
    var sourceIdentifier: String? = nil
}

@MainActor
final class OccasionManager: ObservableObject {
    @Published private(set) var occasions: [OccasionItem] = []
    @Published var notificationStatus = "Not requested"

    private let storageKey = "ai.smart.keyboard.occasions.v1"
    private let center = UNUserNotificationCenter.current()

    init() {
        load()
        refreshFloatingHolidayDates()
        refreshNotificationStatus()
        rescheduleAllNotifications()
    }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([OccasionItem].self, from: data) else {
            occasions = []
            return
        }
        occasions = saved.sorted { monthDayKey($0.date) < monthDayKey($1.date) }
    }

    func add(title: String, date: Date, category: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        let item = OccasionItem(title: cleanTitle, date: date, category: category)
        occasions.append(item)
        save()
        rescheduleAllNotifications()
    }

    func addCommonUSHolidays(for year: Int = Calendar.current.component(.year, from: Date())) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        func date(month: Int, day: Int) -> Date? {
            calendar.date(from: DateComponents(year: year, month: month, day: day))
        }
        func nthWeekday(month: Int, weekday: Int, occurrence: Int) -> Date? {
            guard let first = date(month: month, day: 1) else { return nil }
            let firstWeekday = calendar.component(.weekday, from: first)
            let offset = (weekday - firstWeekday + 7) % 7
            return calendar.date(byAdding: .day, value: offset + (occurrence - 1) * 7, to: first)
        }
        func lastWeekday(month: Int, weekday: Int) -> Date? {
            guard let range = calendar.range(of: .day, in: .month, for: date(month: month, day: 1) ?? Date()),
                  let last = date(month: month, day: range.count) else { return nil }
            let lastWeekdayValue = calendar.component(.weekday, from: last)
            let offset = (lastWeekdayValue - weekday + 7) % 7
            return calendar.date(byAdding: .day, value: -offset, to: last)
        }

        func easterSunday() -> Date? {
            let a = year % 19
            let b = year / 100
            let c = year % 100
            let d = b / 4
            let e = b % 4
            let f = (b + 8) / 25
            let g = (b - f + 1) / 3
            let h = (19 * a + b - d - g + 15) % 30
            let i = c / 4
            let k = c % 4
            let l = (32 + 2 * e + 2 * i - h - k) % 7
            let m = (a + 11 * h + 22 * l) / 451
            let value = h + l - 7 * m + 114
            let month = value / 31
            let day = (value % 31) + 1
            return date(month: month, day: day)
        }

        let holidays: [(String, Date?)] = [
            ("New Year's Day", date(month: 1, day: 1)),
            ("Martin Luther King Jr. Day", nthWeekday(month: 1, weekday: 2, occurrence: 3)),
            ("Valentine's Day", date(month: 2, day: 14)),
            ("Easter Sunday", easterSunday()),
            ("Presidents' Day", nthWeekday(month: 2, weekday: 2, occurrence: 3)),
            ("Mother's Day", nthWeekday(month: 5, weekday: 1, occurrence: 2)),
            ("Memorial Day", lastWeekday(month: 5, weekday: 2)),
            ("Father's Day", nthWeekday(month: 6, weekday: 1, occurrence: 3)),
            ("Juneteenth", date(month: 6, day: 19)),
            ("Independence Day", date(month: 7, day: 4)),
            ("Labor Day", nthWeekday(month: 9, weekday: 2, occurrence: 1)),
            ("Indigenous Peoples' Day", nthWeekday(month: 10, weekday: 2, occurrence: 2)),
            ("Halloween", date(month: 10, day: 31)),
            ("Veterans Day", date(month: 11, day: 11)),
            ("Christmas Eve", date(month: 12, day: 24)),
            ("Thanksgiving Day", nthWeekday(month: 11, weekday: 5, occurrence: 4)),
            ("Christmas Day", date(month: 12, day: 25)),
            ("New Year's Eve", date(month: 12, day: 31))
        ]

        var added = 0
        for (name, holidayDate) in holidays {
            guard let holidayDate else { continue }
            let exists = occasions.contains {
                $0.title == name && $0.category == "Holiday"
            }
            if !exists {
                let item = OccasionItem(title: name, date: holidayDate, category: "Holiday")
                occasions.append(item)
                scheduleNotifications(for: item)
                added += 1
            }
        }
        if added > 0 {
            save()
            rescheduleAllNotifications()
        }
        return added
    }

    func importContactBirthdays() async throws -> Int {
        let contactStore = CNContactStore()
        let status = CNContactStore.authorizationStatus(for: .contacts)
        let authorized: Bool
        if status == .authorized {
            authorized = true
        } else if status == .notDetermined {
            authorized = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
                contactStore.requestAccess(for: .contacts) { granted, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: granted)
                    }
                }
            }
        } else if #available(iOS 18.0, *), status == .limited {
            authorized = true
        } else {
            authorized = false
        }

        guard authorized else {
            throw NSError(
                domain: "OccasionManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Contacts access was not allowed. You can enable it in iPhone Settings."]
            )
        }

        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactIdentifierKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var imported = 0
        var updatedItems = occasions
        let existingIdentifiers = Set(updatedItems.compactMap(\.sourceIdentifier))

        try contactStore.enumerateContacts(with: request) { contact, _ in
            guard let birthday = contact.birthday,
                  let month = birthday.month,
                  let day = birthday.day,
                  !contact.identifier.isEmpty,
                  !existingIdentifiers.contains(contact.identifier) else { return }

            var components = DateComponents()
            components.calendar = Calendar.current
            components.year = Calendar.current.component(.year, from: Date())
            components.month = month
            components.day = day
            guard let birthdayDate = Calendar.current.date(from: components) else { return }

            let fullName = [contact.givenName, contact.familyName]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let displayName = fullName.isEmpty ? "Contact birthday" : fullName
            updatedItems.append(
                OccasionItem(
                    title: displayName,
                    date: birthdayDate,
                    category: "Birthday",
                    sourceIdentifier: contact.identifier
                )
            )
            imported += 1
        }

        occasions = updatedItems
        save()
        if imported > 0 {
            rescheduleAllNotifications()
        }
        return imported
    }

    func delete(_ item: OccasionItem) {
        occasions.removeAll { $0.id == item.id }
        save()
        center.getPendingNotificationRequests { [center] requests in
            let identifiers = requests.map(\.identifier)
                .filter { $0.hasPrefix(item.id.uuidString + ".") }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
        rescheduleAllNotifications()
    }

    func requestReminderPermission() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            notificationStatus = granted ? "Notifications allowed" : "Notifications not allowed"
            if granted {
                rescheduleAllNotifications()
            }
        } catch {
            notificationStatus = "Notification permission error: \(error.localizedDescription)"
        }
    }

    func refreshNotificationStatus() {
        center.getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    self?.notificationStatus = "Notifications allowed"
                case .denied:
                    self?.notificationStatus = "Notifications denied in iPhone Settings"
                case .notDetermined:
                    self?.notificationStatus = "Not requested"
                @unknown default:
                    self?.notificationStatus = "Unknown notification status"
                }
            }
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(occasions) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        occasions.sort { monthDayKey($0.date) < monthDayKey($1.date) }
    }

    private func monthDayKey(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.month, .day], from: date)
        return (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    private func refreshFloatingHolidayDates() {
        let year = Calendar.current.component(.year, from: Date())
        var changed = false
        for index in occasions.indices {
            guard let updatedDate = floatingHolidayDate(named: occasions[index].title, year: year) else {
                continue
            }
            if Calendar.current.dateComponents([.year, .month, .day], from: occasions[index].date)
                != Calendar.current.dateComponents([.year, .month, .day], from: updatedDate) {
                occasions[index].date = updatedDate
                changed = true
            }
        }
        if changed { save() }
    }

    private func floatingHolidayDate(named title: String, year: Int) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current

        func date(month: Int, day: Int) -> Date? {
            calendar.date(from: DateComponents(year: year, month: month, day: day))
        }
        func nthWeekday(month: Int, weekday: Int, occurrence: Int) -> Date? {
            guard let first = date(month: month, day: 1) else { return nil }
            let firstWeekday = calendar.component(.weekday, from: first)
            let offset = (weekday - firstWeekday + 7) % 7
            return calendar.date(byAdding: .day, value: offset + (occurrence - 1) * 7, to: first)
        }
        func lastWeekday(month: Int, weekday: Int) -> Date? {
            guard let first = date(month: month, day: 1),
                  let range = calendar.range(of: .day, in: .month, for: first),
                  let last = date(month: month, day: range.count) else { return nil }
            let lastWeekdayValue = calendar.component(.weekday, from: last)
            let offset = (lastWeekdayValue - weekday + 7) % 7
            return calendar.date(byAdding: .day, value: -offset, to: last)
        }
        func easterSunday() -> Date? {
            let a = year % 19
            let b = year / 100
            let c = year % 100
            let d = b / 4
            let e = b % 4
            let f = (b + 8) / 25
            let g = (b - f + 1) / 3
            let h = (19 * a + b - d - g + 15) % 30
            let i = c / 4
            let k = c % 4
            let l = (32 + 2 * e + 2 * i - h - k) % 7
            let m = (a + 11 * h + 22 * l) / 451
            let value = h + l - 7 * m + 114
            return date(month: value / 31, day: (value % 31) + 1)
        }

        switch title {
        case "Martin Luther King Jr. Day":
            return nthWeekday(month: 1, weekday: 2, occurrence: 3)
        case "Presidents' Day":
            return nthWeekday(month: 2, weekday: 2, occurrence: 3)
        case "Easter Sunday":
            return easterSunday()
        case "Mother's Day":
            return nthWeekday(month: 5, weekday: 1, occurrence: 2)
        case "Memorial Day":
            return lastWeekday(month: 5, weekday: 2)
        case "Father's Day":
            return nthWeekday(month: 6, weekday: 1, occurrence: 3)
        case "Labor Day":
            return nthWeekday(month: 9, weekday: 2, occurrence: 1)
        case "Indigenous Peoples' Day":
            return nthWeekday(month: 10, weekday: 2, occurrence: 2)
        case "Thanksgiving Day":
            return nthWeekday(month: 11, weekday: 5, occurrence: 4)
        default:
            return nil
        }
    }

    private func nextOccurrenceSortDate(for item: OccasionItem) -> Date {
        let calendar = Calendar.current
        let now = Date()
        let year = calendar.component(.year, from: now)
        if let movable = floatingHolidayDate(named: item.title, year: year) {
            return movable >= calendar.startOfDay(for: now)
                ? movable
                : (floatingHolidayDate(named: item.title, year: year + 1) ?? movable)
        }
        let parts = calendar.dateComponents([.month, .day], from: item.date)
        var candidate = DateComponents()
        candidate.year = year
        candidate.month = parts.month
        candidate.day = parts.day
        if let thisYear = calendar.date(from: candidate),
           thisYear >= calendar.startOfDay(for: now) {
            return thisYear
        }
        candidate.year = year + 1
        return calendar.date(from: candidate) ?? item.date
    }

    // iOS limits the number of pending local notifications. Three alerts per
    // occasion means 21 occasions use at most 63 pending requests.
    private func rescheduleAllNotifications() {
        let selected = occasions
            .sorted { nextOccurrenceSortDate(for: $0) < nextOccurrenceSortDate(for: $1) }
            .prefix(21)
        let itemsToSchedule = Array(selected)

        center.getPendingNotificationRequests { [weak self] requests in
            Task { @MainActor in
                guard let self else { return }
                let prefixes = self.occasions.map { $0.id.uuidString + "." }
                let identifiers = requests.map(\.identifier).filter { identifier in
                    prefixes.contains { identifier.hasPrefix($0) }
                }
                self.center.removePendingNotificationRequests(withIdentifiers: identifiers)
                for item in itemsToSchedule {
                    self.scheduleNotifications(for: item)
                }
            }
        }
    }

    private func scheduleNotifications(for item: OccasionItem) {
        let calendar = Calendar.current
        let now = Date()
        let plans: [(String, Int, String)] = [
            ("week", -7, "Coming up next week"),
            ("day", -1, "Coming up tomorrow"),
            ("today", 0, "Today is the occasion")
        ]

        let currentYear = calendar.component(.year, from: now)
        let currentOccurrence = floatingHolidayDate(named: item.title, year: currentYear)
        let nextOccurrence: Date?
        if let currentOccurrence, currentOccurrence >= calendar.startOfDay(for: now) {
            nextOccurrence = currentOccurrence
        } else {
            nextOccurrence = floatingHolidayDate(named: item.title, year: currentYear + 1)
        }

        if let occurrence = nextOccurrence {
            for (suffix, offset, heading) in plans {
                guard let reminderDate = calendar.date(byAdding: .day, value: offset, to: occurrence) else {
                    continue
                }
                var components = calendar.dateComponents([.year, .month, .day], from: reminderDate)
                components.hour = 9
                components.minute = 0

                let content = UNMutableNotificationContent()
                content.title = "\(heading): \(item.title)"
                content.body = suffix == "week"
                    ? "A week from now: prepare a personalized greeting or card."
                    : (suffix == "day" ? "Prepare your message or card for tomorrow." : "Open AI Smart Keyboard to prepare or share your greeting.")
                content.sound = .default

                let request = UNNotificationRequest(
                    identifier: "\(item.id.uuidString).\(currentYear).\(suffix)",
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                )
                center.add(request)
            }
            return
        }

        guard currentOccurrence == nil else { return }
        for (suffix, offset, heading) in plans {
            guard let reminderDate = calendar.date(byAdding: .day, value: offset, to: item.date) else {
                continue
            }
            let components = calendar.dateComponents([.month, .day], from: reminderDate)
            var triggerComponents = DateComponents()
            triggerComponents.month = components.month
            triggerComponents.day = components.day
            triggerComponents.hour = 9
            triggerComponents.minute = 0

            let content = UNMutableNotificationContent()
            content.title = "\(heading): \(item.title)"
            content.body = suffix == "week"
                ? "A week from now: prepare a personalized greeting or card."
                : (suffix == "day" ? "Prepare your message or card for tomorrow." : "Open AI Smart Keyboard to prepare or share your greeting.")
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: "\(item.id.uuidString).\(suffix)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
            )
            center.add(request)
        }
    }
}
