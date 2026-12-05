import SwiftUI

struct FlirtRomanceAssistantView: View {
    @AppStorage("aiBackendBaseURL") private var backendBaseURL = "https://ai-smart-keyboard-api.onrender.com"
    @State private var mode = "compose"
    @State private var inputText = ""
    @State private var tone = "Charming"
    @State private var context = "Getting to know each other"
    @State private var intensity = 3.0
    @State private var suggestions: [String] = []
    @State private var errorMessage: String?
    @State private var isGenerating = false

    private let tones = ["Sweet", "Playful", "Charming", "Confident", "Romantic", "Witty", "Subtle"]
    private let contexts = [
        "New connection",
        "Getting to know each other",
        "Dating",
        "Partner",
        "Long-term relationship"
    ]

    private var cleanInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func generate() async {
        guard !cleanInput.isEmpty else { return }
        isGenerating = true
        errorMessage = nil
        suggestions = []
        defer { isGenerating = false }

        do {
            suggestions = try await AIBackendClient.generateFlirtMessages(
                message: cleanInput,
                tone: tone,
                context: context,
                mode: mode,
                intensity: Int(intensity),
                baseURL: backendBaseURL
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var body: some View {
        Form {
            Section("What do you want to do?") {
                Picker("Mode", selection: $mode) {
                    Text("Write a message").tag("compose")
                    Text("Reply to a message").tag("reply")
                }
                .pickerStyle(.segmented)

                TextEditor(text: $inputText)
                    .frame(minHeight: 125)
                    .overlay(alignment: .topLeading) {
                        if inputText.isEmpty {
                            Text(mode == "reply"
                                 ? "Paste the message you received. The assistant will suggest thoughtful replies."
                                 : "Tell the assistant what you want to say, or describe the situation.")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
            }

            Section("Personalize the message") {
                Picker("Style", selection: $tone) {
                    ForEach(tones, id: \.self) { Text($0).tag($0) }
                }

                Picker("Relationship context", selection: $context) {
                    ForEach(contexts, id: \.self) { Text($0).tag($0) }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Flirt intensity")
                        Spacer()
                        Text("\(Int(intensity))/5")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(value: $intensity, in: 1...5, step: 1)
                    HStack {
                        Text("Subtle")
                        Spacer()
                        Text("Bold, still respectful")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            Section("AI message suggestions") {
                Button {
                    Task { await generate() }
                } label: {
                    if isGenerating {
                        HStack {
                            ProgressView()
                            Text("Creating your messages…")
                        }
                    } else {
                        Label("Generate 3 Suggestions", systemImage: "sparkles")
                    }
                }
                .disabled(cleanInput.isEmpty || isGenerating)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if suggestions.isEmpty && !isGenerating {
                    Text("Your three personalized suggestions will appear here. Review and edit before sharing.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Option \(index + 1)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(suggestion)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ShareLink(item: suggestion) {
                            Label("Share this message", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .padding(.vertical, 5)
                }
            }

            Section("Privacy and boundaries") {
                Text("Only the text you enter and the selected style, context, mode, and intensity are sent to your configured AI backend when you tap Generate. The assistant is designed to keep messages respectful, non-explicit, and free of pressure or manipulation. It does not read your Messages inbox or send messages automatically.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("AI backend") {
                TextField("Backend HTTPS URL", text: $backendBaseURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("Your API key stays privately on the server. Do not paste it into this app or into a message.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Flirt & Romance")
    }
}
