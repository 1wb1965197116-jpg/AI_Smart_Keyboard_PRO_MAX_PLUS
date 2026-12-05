import SwiftUI

struct SmartRepliesAssistantView: View {
    @AppStorage("aiBackendBaseURL") private var backendBaseURL = "https://ai-smart-keyboard-api.onrender.com"
    @State private var incomingMessage = ""
    @State private var tone = "Natural"
    @State private var context = "Everyday conversation"
    @State private var goal = "Continue the conversation"
    @State private var replies: [String] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let tones = [
        "Natural", "Friendly", "Warm", "Professional", "Casual",
        "Funny", "Empathetic", "Confident", "Short", "Playful"
    ]
    private let contexts = [
        "Everyday conversation", "Friend", "Family", "Work", "Customer service",
        "Dating", "Making plans", "Apology or misunderstanding"
    ]
    private let goals = [
        "Continue the conversation", "Answer clearly", "Ask a follow-up question",
        "Make plans", "Set a polite boundary", "Say thank you",
        "Apologize", "Keep it brief"
    ]

    var body: some View {
        Form {
            Section("Incoming message") {
                TextEditor(text: $incomingMessage)
                    .frame(minHeight: 130)
                Text("\(incomingMessage.count)/4000 characters")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("How should AI respond?") {
                Picker("Tone", selection: $tone) {
                    ForEach(tones, id: \.self) { Text($0) }
                }
                Picker("Context", selection: $context) {
                    ForEach(contexts, id: \.self) { Text($0) }
                }
                Picker("Goal", selection: $goal) {
                    ForEach(goals, id: \.self) { Text($0) }
                }
            }

            Section {
                Button {
                    Task { await generateReplies() }
                } label: {
                    HStack {
                        Spacer()
                        if isLoading {
                            ProgressView().padding(.trailing, 6)
                            Text("Creating replies…")
                        } else {
                            Label("Generate 3 Smart Replies", systemImage: "sparkles")
                        }
                        Spacer()
                    }
                }
                .disabled(isLoading || incomingMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || incomingMessage.count > 4000)
            }

            if let errorMessage {
                Section("Could not generate replies") {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }

            if !replies.isEmpty {
                Section("Your reply suggestions") {
                    ForEach(replies.indices, id: \.self) { index in
                        let reply = replies[index]
                        VStack(alignment: .leading, spacing: 10) {
                            Text("OPTION \(index + 1)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(reply)
                                .textSelection(.enabled)
                            ShareLink(item: reply) {
                                Label("Share this reply", systemImage: "square.and.arrow.up")
                                    .font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }

            Section("Privacy") {
                Text("The app sends only the message you paste and your selected tone, context, and goal when you tap Generate. It does not read your Messages inbox or send a text automatically. Review each suggestion before sharing.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Smart Replies")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func generateReplies() async {
        isLoading = true
        errorMessage = nil
        replies = []
        defer { isLoading = false }

        do {
            replies = try await AIBackendClient.generateSmartReplies(
                message: incomingMessage,
                tone: tone,
                context: context,
                goal: goal,
                baseURL: backendBaseURL
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
