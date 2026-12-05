import SwiftUI

struct OccasionGreetingView: View {
    let occasion: OccasionItem

    @AppStorage("aiBackendBaseURL") private var backendBaseURL = "https://ai-smart-keyboard-api.onrender.com"
    @State private var recipient = ""
    @State private var tone = "Warm"
    @State private var relationship = "Family"
    @State private var greetings: [String] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let tones = ["Heartfelt", "Warm", "Funny", "Simple", "Religious", "Formal", "Playful", "Romantic"]
    private let relationships = ["Family", "Friend", "Partner", "Coworker", "Neighbor", "Customer", "General"]

    var body: some View {
        Form {
            Section("Occasion") {
                LabeledContent("Type", value: occasion.category)
                LabeledContent("Occasion", value: occasion.title)
                LabeledContent("Date", value: occasion.date.formatted(date: .long, time: .omitted))
                TextField("Recipient name (optional)", text: $recipient)
            }

            Section("Greeting style") {
                Picker("Tone", selection: $tone) {
                    ForEach(tones, id: \.self) { Text($0) }
                }
                Picker("Relationship", selection: $relationship) {
                    ForEach(relationships, id: \.self) { Text($0) }
                }
            }

            Section {
                Button {
                    Task { await createGreetings() }
                } label: {
                    HStack {
                        Spacer()
                        if isLoading {
                            ProgressView().padding(.trailing, 6)
                            Text("Creating greetings…")
                        } else {
                            Label("Create 3 Greeting Messages", systemImage: "sparkles")
                        }
                        Spacer()
                    }
                }
                .disabled(isLoading || recipient.count > 100)
            }

            if let errorMessage {
                Section("Unable to create greetings") {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }

            if !greetings.isEmpty {
                Section("Choose a greeting") {
                    ForEach(greetings.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 10) {
                            Text("OPTION \(index + 1)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(greetings[index])
                                .textSelection(.enabled)
                            ShareLink(item: greetings[index]) {
                                Label("Share this greeting", systemImage: "square.and.arrow.up")
                                    .font(.subheadline)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }

            Section("Review before sharing") {
                Text("AI creates suggestions only. Check names and wording, then choose whether to share the message. Nothing is sent automatically.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Occasion Greetings")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func createGreetings() async {
        isLoading = true
        errorMessage = nil
        greetings = []
        defer { isLoading = false }

        do {
            greetings = try await AIBackendClient.generateOccasionGreetings(
                occasion: occasion.title,
                category: occasion.category,
                recipient: recipient,
                tone: tone,
                relationship: relationship,
                baseURL: backendBaseURL
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
