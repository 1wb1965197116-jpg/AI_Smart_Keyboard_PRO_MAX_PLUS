import SwiftUI

struct SportsMessageCardView: View {
    let game: SportsGame
    @State private var standoutTeam = ""
    @State private var score = ""
    @State private var style = "Good game"
    @State private var senderNote = ""

    private let styles = ["Good game", "Congratulations", "Friendly rivalry", "Sports fan hype", "Respectful"]

    private var cardMessage: String {
        let team = standoutTeam.isEmpty ? game.homeTeam : standoutTeam
        let cleanScore = score.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = senderNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let scoreLine = cleanScore.isEmpty ? "" : "\nFinal/update: \(cleanScore)"
        let personalLine = note.isEmpty ? "" : "\n\n\(note)"

        let message: String
        switch style {
        case "Congratulations":
            message = "Congratulations to the \(team)! What a performance."
        case "Friendly rivalry":
            message = "The \(team) showed up today! Great game — we'll see what happens next time."
        case "Sports fan hype":
            message = "WHAT A GAME! \(team) brought the energy. That's how you compete!"
        case "Respectful":
            message = "Great effort by the \(team). That was an entertaining game and a performance worth recognizing."
        default:
            message = "\(team) played a good game! Great effort and a strong performance."
        }
        return "🏈 GAME DAY UPDATE 🏈\n\n\(message)\(scoreLine)\(personalLine)\n\n— Sent with AI Smart Keyboard PRO MAX PLUS"
    }

    var body: some View {
        Form {
            Section("Create a game card message") {
                Picker("Team to recognize", selection: $standoutTeam) {
                    Text(game.homeTeam).tag(game.homeTeam)
                    Text(game.awayTeam).tag(game.awayTeam)
                }
                Picker("Message style", selection: $style) {
                    ForEach(styles, id: \.self) { Text($0).tag($0) }
                }
                TextField("Score or game result (optional)", text: $score)
                TextField("Add a personal note (optional)", text: $senderNote, axis: .vertical)
                    .lineLimit(2...4)
            }

            Section("Card preview") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("🏆 GAME DAY UPDATE")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.8))
                    Text("\(standoutTeam.isEmpty ? game.homeTeam : standoutTeam)")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text(style.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(cardMessage.replacingOccurrences(of: "🏈 GAME DAY UPDATE 🏈\n\n", with: ""))
                        .font(.body)
                        .foregroundStyle(.white)
                    Spacer(minLength: 2)
                    Text(game.league.isEmpty ? "SPORTS FAN CARD" : game.league.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .padding(20)
                .frame(maxWidth: .infinity, minHeight: 230, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [Color.indigo, Color.black],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 22)
                )
            }

            Section {
                ShareLink(item: cardMessage) {
                    Label("Share Card Message", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                Text("Choose Messages or another app, select the recipients, and approve the message. This shares the card wording as text; an exportable image-card feature can be added separately.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Game Message Card")
        .onAppear {
            if standoutTeam.isEmpty { standoutTeam = game.homeTeam }
            score = game.scoreUpdate
        }
    }
}
