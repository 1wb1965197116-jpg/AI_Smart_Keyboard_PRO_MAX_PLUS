import SwiftUI

struct FeatureHubView: View {
    private let features: [(String, String, String)] = [
        ("AI Writer", "Draft, rewrite, summarize, and improve messages.", "text.alignleft"),
        ("Smart Replies", "Create suggested replies to incoming messages.", "bubble.left.and.bubble.right"),
        ("Flirt & Romance Assistant", "Playful, sweet, confident, funny, or romantic message ideas with adjustable boundaries.", "heart"),
        ("Translation", "Translate text between supported languages.", "character.bubble"),
        ("Calligraphy Studio", "Create decorative lettering, invitations, and greeting-card designs.", "signature"),
        ("Handwriting & Signature Studio", "Explore handwriting styles and signature concepts.", "pencil.tip"),
        ("Fonts, Symbols & Themes", "Choose keyboard appearance and text styles.", "textformat")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Sports and live updates") {
                    NavigationLink {
                        SportsReminderView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Sports Game & Update Reminders").font(.headline)
                                Text("Save matchups, get game-day alerts, and share score updates.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "sportscourt").foregroundStyle(.indigo)
                        }
                    }

                    NavigationLink {
                        SportsReplyAssistantView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Sports Message Reply Assistant").font(.headline)
                                Text("Paste a sports message and prepare friendly, excited, or rivalry-style replies.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "bubble.left.and.text.bubble.right").foregroundStyle(.indigo)
                        }
                    }
                }

                Section("Personal occasions") {
                    NavigationLink {
                        BirthdayHolidayView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Birthday & Holiday Manager").font(.headline)
                                Text("Save occasions and schedule annual reminders.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "gift").foregroundStyle(.indigo)
                        }
                    }
                }

                Section("Writing and creative tools") {
                    ForEach(features, id: \.0) { feature in
                        HStack(spacing: 14) {
                            Image(systemName: feature.2)
                                .font(.title2)
                                .foregroundStyle(.indigo)
                                .frame(width: 34)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(feature.0).font(.headline)
                                Text(feature.1)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            .navigationTitle("AI Studio")
            .safeAreaInset(edge: .bottom) {
                Text("AI provider connections and advanced studio workflows are planned but not connected in this foundation.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
    }
}