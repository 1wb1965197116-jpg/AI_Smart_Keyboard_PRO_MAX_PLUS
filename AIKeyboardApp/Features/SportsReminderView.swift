import SwiftUI
import UserNotifications

struct SportsGame: Identifiable, Codable {
    var id: UUID
    var homeTeam: String
    var awayTeam: String
    var league: String
    var startDate: Date
    var recipients: String
    var reminderBeforeMinutes: Int
    var scoreUpdate: String

    var title: String { "\(awayTeam) at \(homeTeam)" }
}

@MainActor
final class SportsReminderStore: ObservableObject {
    @Published private(set) var games: [SportsGame] = []
    private let storageKey = "sportsReminderGames.v1"

    init() { load() }

    func add(_ game: SportsGame) {
        games.append(game)
        games.sort { $0.startDate < $1.startDate }
        save()
        scheduleNotifications(for: game)
    }

    func remove(_ game: SportsGame) {
        games.removeAll { $0.id == game.id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["sports-start-\(game.id)", "sports-result-\(game.id)"]
        )
        save()
    }

    func updateScore(_ game: SportsGame, score: String) {
        guard let index = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[index].scoreUpdate = score
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([SportsGame].self, from: data) else { return }
        games = decoded.sorted { $0.startDate < $1.startDate }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(games) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func scheduleNotifications(for game: SportsGame) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let startDate = game.startDate.addingTimeInterval(TimeInterval(-game.reminderBeforeMinutes * 60))
            if startDate > Date() {
                let start = UNMutableNotificationContent()
                start.title = "Game day: \(game.title)"
                start.body = "Your game reminder is here. Get ready to send an update."
                start.sound = .default
                let components = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: startDate
                )
                let request = UNNotificationRequest(
                    identifier: "sports-start-\(game.id)",
                    content: start,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                )
                center.add(request)
            }

            let resultDate = game.startDate.addingTimeInterval(3 * 60 * 60)
            if resultDate > Date() {
                let result = UNMutableNotificationContent()
                result.title = "Game update: \(game.title)"
                result.body = "Add the score or final result, then share it with your people."
                result.sound = .default
                let components = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: resultDate
                )
                let request = UNNotificationRequest(
                    identifier: "sports-result-\(game.id)",
                    content: result,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                )
                center.add(request)
            }
        }
    }
}

struct SportsReminderView: View {
    @StateObject private var store = SportsReminderStore()
    @State private var showingAdd = false

    var body: some View {
        List {
            Section {
                Text("Save a matchup and game time. Your iPhone can remind you before the game and prompt you to share a score update afterward.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Upcoming games") {
                if store.games.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "sportscourt").font(.largeTitle).foregroundStyle(.secondary)
                        Text("No games saved").font(.headline)
                        Text("Tap Add Game to create your first game reminder.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 24)
                } else {
                    ForEach(store.games) { game in
                        NavigationLink {
                            SportsGameDetailView(game: game, store: store)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(game.title).font(.headline)
                                Text(game.league.isEmpty ? "Sports game" : game.league)
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(game.startDate.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline)
                            }
                            .padding(.vertical, 4)
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.remove(game) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Sports Updates")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingAdd = true } label: {
                    Label("Add Game", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                AddSportsGameView { game in store.add(game) }
            }
        }
    }
}

struct AddSportsGameView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var homeTeam = ""
    @State private var awayTeam = ""
    @State private var league = ""
    @State private var startDate = Date().addingTimeInterval(3600)
    @State private var recipients = ""
    @State private var reminderMinutes = 30

    var onSave: (SportsGame) -> Void

    var body: some View {
        Form {
            Section("Matchup") {
                TextField("Home team", text: $homeTeam)
                TextField("Away team", text: $awayTeam)
                TextField("League (NBA, NFL, MLB, NHL, etc.)", text: $league)
                DatePicker("Game date and time", selection: $startDate, in: Date()...)
            }
            Section("Reminder") {
                Picker("Remind me before", selection: $reminderMinutes) {
                    Text("At game time").tag(0)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("1 hour").tag(60)
                    Text("2 hours").tag(120)
                }
                TextField("People to send updates to (optional)", text: $recipients, axis: .vertical)
                    .lineLimit(2...4)
            }
            Section {
                Text("The app schedules an iPhone reminder before the game and another prompt about three hours after the scheduled start. It does not automatically send messages.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Add Game")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    let game = SportsGame(
                        id: UUID(),
                        homeTeam: homeTeam.trimmingCharacters(in: .whitespacesAndNewlines),
                        awayTeam: awayTeam.trimmingCharacters(in: .whitespacesAndNewlines),
                        league: league,
                        startDate: startDate,
                        recipients: recipients,
                        reminderBeforeMinutes: reminderMinutes,
                        scoreUpdate: ""
                    )
                    onSave(game)
                    dismiss()
                }
                .disabled(homeTeam.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          awayTeam.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

struct SportsGameDetailView: View {
    let game: SportsGame
    @ObservedObject var store: SportsReminderStore
    @State private var score = ""

    private var shareText: String {
        let matchup = game.title
        let result = score.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty
            ? "Sports update: \(matchup)."
            : "Sports update: \(matchup) — \(result)."
    }

    var body: some View {
        Form {
            Section("Game") {
                LabeledContent("Matchup", value: game.title)
                LabeledContent("League", value: game.league.isEmpty ? "Not specified" : game.league)
                LabeledContent("Scheduled", value: game.startDate.formatted(date: .complete, time: .shortened))
                if !game.recipients.isEmpty {
                    LabeledContent("People", value: game.recipients)
                }
            }
            Section("AI-style message card") {\n                NavigationLink {\n                    SportsMessageCardView(game: game)\n                } label: {\n                    Label("Create a Good Game Card", systemImage: "rectangle.portrait.on.rectangle.portrait")\n                }\n                Text("Create a positive, congratulatory, hype, or friendly-rivalry message to share with friends.")\n                    .font(.footnote).foregroundStyle(.secondary)\n            }\n            Section("Score or game update") {
                TextField("Example: Knicks 108 – Nets 101, final", text: $score, axis: .vertical)
                    .lineLimit(2...5)
                ShareLink(item: shareText) {
                    Label("Share Sports Update", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .disabled(score.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Text("Review the message in the share sheet and choose Messages or another app. You control who receives it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Game Update")
        .onAppear { score = game.scoreUpdate }
        .onChange(of: score) { newValue in store.updateScore(game, score: newValue) }
    }
}
