import SwiftUI

struct FeatureHubView: View {
    private let features: [(String, String, String)] = [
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
                                Text("Save birthdays, add common U.S. holidays, import Contacts birthdays, and create AI greeting messages.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "gift").foregroundStyle(.indigo)
                        }
                    }
                }

                Section("AI messaging") {
                    NavigationLink {
                        SmartRepliesAssistantView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Smart Replies").font(.headline)
                                Text("Paste any incoming message and get three replies matched to your tone, situation, and goal.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "bubble.left.and.bubble.right.fill").foregroundStyle(.indigo)
                        }
                    }


                    NavigationLink {
                        AIWritingAssistantView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("AI Writer").font(.headline)
                                Text("Write, rewrite, proofread, and summarize text in different tones.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "text.alignleft").foregroundStyle(.indigo)
                        }
                    }

                    NavigationLink {
                        FlirtRomanceAssistantView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Flirt & Romance Assistant").font(.headline)
                                Text("Write playful messages or thoughtful replies with adjustable tone, relationship context, and intensity.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "heart").foregroundStyle(.pink)
                        }
                    }
                }

                Section("Documents and signatures") {
                    NavigationLink {
                        DocumentToolsView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Document AutoFill & Signatures").font(.headline)
                                Text("Save reusable details, fill document fields, create typed or handwritten signatures, and review before sharing.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "signature").foregroundStyle(.indigo)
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
                Text("Smart Replies, AI Writer, Sports Replies, and Flirt & Romance use your configured AI backend. Other creative tools are planned for future integration.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
    }
}