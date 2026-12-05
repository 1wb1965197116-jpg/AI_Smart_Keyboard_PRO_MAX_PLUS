import Foundation
import EventKit
import Combine

@MainActor
final class CalendarSyncManager: ObservableObject {
    @Published private(set) var authorizationStatus: EKAuthorizationStatus
    @Published private(set) var events: [EKEvent] = []
    @Published private(set) var isLoading = false
    @Published var message: String?

    private let eventStore = EKEventStore()
    private var storeObserver: NSObjectProtocol?

    init() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAuthorizationStatus()
                self?.loadUpcomingEvents()
            }
        }
    }

    deinit {
        if let storeObserver {
            NotificationCenter.default.removeObserver(storeObserver)
        }
    }

    var hasFullAccess: Bool {
        if #available(iOS 17.0, *) {
            return authorizationStatus == .fullAccess
        } else {
            return authorizationStatus == .authorized
        }
    }

    var canAddEvents: Bool {
        if #available(iOS 17.0, *) {
            return authorizationStatus == .fullAccess || authorizationStatus == .writeOnly
        } else {
            return authorizationStatus == .authorized
        }
    }

    var statusDescription: String {
        if #available(iOS 17.0, *) {
            switch authorizationStatus {
            case .fullAccess: return "Full calendar access"
            case .writeOnly: return "Add-events-only access"
            case .denied: return "Access denied"
            case .restricted: return "Restricted by iPhone settings"
            case .notDetermined: return "Not connected"
            @unknown default: return "Unknown permission status"
            }
        } else {
            switch authorizationStatus {
            case .authorized: return "Calendar access granted"
            case .denied: return "Access denied"
            case .restricted: return "Restricted by iPhone settings"
            case .notDetermined: return "Not connected"
            @unknown default: return "Unknown permission status"
            }
        }
    }

    func refreshAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    func requestFullCalendarAccess() async {
        message = nil
        do {
            let granted: Bool
            if #available(iOS 17.0, *) {
                granted = try await eventStore.requestFullAccessToEvents()
            } else {
                granted = try await eventStore.requestAccess(to: .event)
            }
            refreshAuthorizationStatus()
            if granted {
                message = "Apple Calendar is connected."
                loadUpcomingEvents()
            } else {
                message = "Calendar access was not granted. You can change this in iPhone Settings."
            }
        } catch {
            refreshAuthorizationStatus()
            message = "Could not request calendar access: \(error.localizedDescription)"
        }
    }

    func requestAddOnlyAccess() async {
        message = nil
        do {
            let granted: Bool
            if #available(iOS 17.0, *) {
                granted = try await eventStore.requestWriteOnlyAccessToEvents()
            } else {
                granted = try await eventStore.requestAccess(to: .event)
            }
            refreshAuthorizationStatus()
            message = granted
                ? "You can now add approved events. Existing events cannot be read with add-only access."
                : "Calendar permission was not granted."
        } catch {
            refreshAuthorizationStatus()
            message = "Could not request add-only access: \(error.localizedDescription)"
        }
    }

    func loadUpcomingEvents() {
        refreshAuthorizationStatus()
        guard hasFullAccess else {
            events = []
            if canAddEvents {
                message = "Add-only access is active. Upgrade to full access to display existing events."
            }
            return
        }

        isLoading = true
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .year, value: 1, to: start) ?? start
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        events = eventStore.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
        isLoading = false
    }

    func addEvent(title: String, date: Date, durationMinutes: Int = 60) {
        refreshAuthorizationStatus()
        guard canAddEvents else {
            message = "Connect Apple Calendar with add-only or full access before adding an event."
            return
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = title
        event.startDate = date
        event.endDate = Calendar.current.date(
            byAdding: .minute,
            value: max(15, durationMinutes),
            to: date
        ) ?? date.addingTimeInterval(3600)
        event.calendar = eventStore.defaultCalendarForNewEvents

        do {
            try eventStore.save(event, span: .thisEvent)
            message = "Added “\(title)” to Apple Calendar."
            loadUpcomingEvents()
        } catch {
            message = "Could not save the event: \(error.localizedDescription)"
        }
    }
}
