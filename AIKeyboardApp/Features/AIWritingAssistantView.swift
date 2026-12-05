import SwiftUI

struct AIWritingAssistantView: View {
    @AppStorage("aiBackendBaseURL") private var backendBaseURL = "https://ai-smart-keyboard-api.onrender.com"
    @State private var task = "Rewrite"
    @State private var tone = "Natural"
    @State private var inputText = ""
    @State private var outputText = ""
    @State private var errorMessage: String?
    @State private var isGenerating = false

    private let tasks = ["Write", "Rewrite", "Proofread", "Summarize"]
    private let tones = ["Natural", "Professional", "Friendly", "Concise", "Persuasive", "Warm"]

    private var cleanInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func generate() async {
        guard !cleanInput.isEmpty else { return }
        isGenerating = true
        errorMessage = nil
        outputText = ""
        defer { isGenerating = false }

        do {
            outputText = try await AIBackendClient.assistWriting(
                text: cleanInput,
                task: task,
                tone: tone,
                baseURL: backendBaseURL
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var body: some View {
        Form {
            Section("Writing task") {
                Picker("What should AI do?", selection: $task) {
                    ForEach(tasks, id: \.self) { Text($0).tag($0) }
                }
                Picker("Tone", selection: $tone) {
                    ForEach(tones, id: \.self) { Text($0).tag($0) }
                }
            }

            Section(task == "Write" ? "What do you want to say?" : "Your text") {
                TextEditor(text: $inputText)
                    .frame(minHeight: 150)
                    .overlay(alignment: .topLeading) {
                        if inputText.isEmpty {
                            Text(task == "Write"
                                 ? "Describe the message, email, post, or note you want AI to write."
                                 : "Paste the text you want AI to work on.")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
            }

            Section("AI result") {
                Button {
                    Task { await generate() }
                } label: {
                    if isGenerating {
                        HStack {
                            ProgressView()
                            Text("Working on your text…")
                        }
                    } else {
                        Label("Generate Writing", systemImage: "sparkles")
                    }
                }
                .disabled(cleanInput.isEmpty || isGenerating)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if !outputText.isEmpty {
                    Text(outputText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ShareLink(item: outputText) {
                        Label("Share result", systemImage: "square.and.arrow.up")
                    }
                } else if !isGenerating {
                    Text("Your finished writing will appear here. Review it before sharing.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Privacy") {
                Text("Only the text you enter and the selected task and tone are sent to your configured backend when you tap Generate Writing. The assistant does not access your other apps or send messages.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("AI backend") {
                TextField("Backend HTTPS URL", text: $backendBaseURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .navigationTitle("AI Writer")
    }
}
