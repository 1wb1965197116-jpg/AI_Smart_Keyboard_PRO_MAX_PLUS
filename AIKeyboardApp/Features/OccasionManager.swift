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
        refreshNotificationStatus()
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
        scheduleNotifications(for: item)
    }

    func importContactBirthdays() async throws -> Int {
        let contactStore = CNContactStore()
        let authorized: Bool
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized:
            authorized = true
        case .notDetermined:
            authorized = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
                contactStore.requestAccess(for: .contacts) { granted, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: granted)
                    }
                }
            }
        case .limited:
            authorized = true
        case .denied, .restricted:
            authorized = false
        @unknown default:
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
            components.year = 2000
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
        for item in updatedItems where item.sourceIdentifier != nil {
            if let identifier = item.sourceIdentifier,
               !existingIdentifiers.contains(identifier) {
                scheduleNotifications(for: item)
            }
        }
        return imported
    }

    func delete(_ item: OccasionItem) {
        occasions.removeAll { $0.id == item.id }
        save()
        center.removePendingNotificationRequests(withIdentifiers: notificationIDs(for: item))
    }

    func requestReminderPermission() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            notificationStatus = granted ? "Notifications allowed" : "Notifications not allowed"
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

    private func notificationIDs(for item: OccasionItem) -> [String] {
        ["week", "day", "today"].map { "\(item.id.uuidString).\($0)" }
    }

    private func scheduleNotifications(for item: OccasionItem) {
        let calendar = Calendar.current
        let plans: [(String, Int, String)] = [
            ("week", -7, "Coming up next week"),
            ("day", -1, "Coming up tomorrow"),
            ("today", 0, "Today is the occasion")
        ]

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
                : (suffix == "day" ? "Prepare your message or card for tomorrow." : "Open AI Smart Keyboard to prepare or send your greeting.")
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: "\(item.id.uuidString).\(suffix)",
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }
}
