import SwiftUI

struct SportsReplyAssistantView: View {
    @AppStorage("aiBackendBaseURL") private var backendBaseURL = "https://ai-smart-keyboard-api.onrender.com"
    @State private var incomingMessage = ""
    @State private var tone = "Friendly"
    @State private var selectedReply = 0
    @State private var aiReplies: [String] = []
    @State private var aiError: String?
    @State private var isGenerating = false

    private let tones = ["Friendly", "Excited", "Respectful", "Playful rivalry", "Short and casual"]

    private var cleanMessage: String {
        incomingMessage.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var detectedTerms: [String] {
        let terms = [
            "49ers", "chiefs", "eagles", "cowboys", "giants", "jets", "bills",
            "lakers", "celtics", "knicks", "nets", "warriors", "bulls",
            "yankees", "mets", "dodgers", "phillies", "braves",
            "rangers", "devils", "flyers", "penguins",
            "touchdown", "quarterback", "playoffs", "final score", "overtime",
            "home run", "slam dunk", "game", "match", "score", "season"
        ]
        let lower = cleanMessage.lowercased()
        return terms.filter { lower.contains($0) }
    }

    private var localReplies: [String] {
        let lower = cleanMessage.lowercased()
        let won = ["won", "win", "victory", "beat", "champions"].contains { lower.contains($0) }
        let lost = ["lost", "loss", "defeated"].contains { lower.contains($0) }

        switch tone {
        case "Excited":
            if won {
                return ["That's what I'm talking about! What a win! 🔥", "Big-time performance. They came ready to play! 🏆", "What a game! The fans definitely got their money's worth!"]
            }
            if lost {
                return ["Tough one, but there's always the next game. Keep the faith!", "Not the result we wanted, but the season isn't over.", "They'll learn from this and come back stronger."]
            }
            return ["That game sounds like it had everything! 🔥", "Now that's a sports conversation! What a matchup!", "I'm ready for the next one already!"]
        case "Respectful":
            return ["Both sides competed hard. It was a game worth watching.", "Credit to the players for the effort and determination.", "A strong performance and a good contest all around."]
        case "Playful rivalry":
            return ["I'll give you that one… enjoy it while it lasts! 😄", "Good game! We'll have our answer next time.", "The rivalry stays alive. See you at the next matchup!"]
        case "Short and casual":
            return ["Great game!", "That was a good one!", "Can't wait for the next matchup."]
        default:
            return ["That was a good game! Always fun talking sports with you.", "I hear you. That's what makes following the game exciting!", "Good point! We'll see how they do in the next one."]
        }
    }

    private var displayedReplies: [String] {
        aiReplies.isEmpty ? localReplies : aiReplies
    }

    private func generateAIReplies() async {
        guard !cleanMessage.isEmpty else { return }
        isGenerating = true
        aiError = nil
        aiReplies = []
        defer { isGenerating = false }

        do {
            aiReplies = try await AIBackendClient.generateSportsReplies(
                message: cleanMessage,
                tone: tone,
                baseURL: backendBaseURL
            )
            selectedReply = 0
        } catch {
            aiError = error.localizedDescription
        }
    }

    var body: some View {
        Form {
            Section("Incoming sports message") {
                TextEditor(text: $incomingMessage)
                    .frame(minHeight: 120)
                    .overlay(alignment: .topLeading) {
                        if incomingMessage.isEmpty {
                            Text("Paste a message here, for example: “The 49ers played a great game tonight!”")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }

                if !cleanMessage.isEmpty {
                    Label(
                        detectedTerms.isEmpty ? "No clear sports context detected" : "Sports context detected",
                        systemImage: detectedTerms.isEmpty ? "info.circle" : "checkmark.seal.fill"
                    )
                    .font(.footnote)
                    .foregroundColor(detectedTerms.isEmpty ? .secondary : .green)

                    if !detectedTerms.isEmpty {
                        Text("Matched terms: " + detectedTerms.prefix(6).joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Reply style") {
                Picker("Tone", selection: $tone) {
                    ForEach(tones, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .onChange(of: tone) { _ in
                    aiReplies = []
                    aiError = nil
                }
            }

            Section("AI backend connection") {
                TextField("https://your-service.onrender.com", text: $backendBaseURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("Enter your deployed backend's HTTPS base URL. The OpenAI API key belongs in the backend's private Render environment variables, never here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button {
                    Task { await generateAIReplies() }
                } label: {
                    if isGenerating {
                        HStack {
                            ProgressView()
                            Text("Generating AI replies…")
                        }
                    } else {
                        Label("Generate AI Replies", systemImage: "sparkles")
                    }
                }
                .disabled(cleanMessage.isEmpty || backendBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isGenerating)

                if let aiError {
                    Text(aiError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            Section(aiReplies.isEmpty ? "Local reply suggestions" : "AI-generated reply suggestions") {
                if cleanMessage.isEmpty {
                    Text("Paste an incoming message to prepare reply suggestions.")
                        .foregroundStyle(.secondary)
                } else {
                    if aiReplies.isEmpty {
                        Text("These local suggestions work without an internet connection. Connect your backend above to generate contextual AI replies.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Array(displayedReplies.enumerated()), id: \.offset) { index, reply in
                        VStack(alignment: .leading, spacing: 9) {
                            Text(reply)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ShareLink(item: reply) {
                                Label("Share this reply", systemImage: "square.and.arrow.up")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedReply = index }
                        .listRowBackground(selectedReply == index ? Color.indigo.opacity(0.10) : Color.clear)
                    }
                }
            }

            Section("Privacy and sending") {
                Text("Only the message you paste and the selected tone are sent to your configured backend when you tap Generate AI Replies. Your backend sends the request to the AI provider. The app does not read your Messages inbox or send texts automatically. Review every suggestion and choose whether to share it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Sports Reply Assistant")
    }
}