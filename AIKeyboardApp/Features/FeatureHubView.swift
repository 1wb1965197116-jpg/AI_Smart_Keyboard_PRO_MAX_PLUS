import SwiftUI

struct FeatureHubView: View {
    private let features: [(String, String, String)] = [
        ("AI Writer", "Draft, rewrite, summarize, and improve messages.", "text.alignleft"),
        ("Smart Replies", "Create suggested replies to incoming messages.", "bubble.left.and.bubble.right"),
        ("Flirt & Romance Assistant", "Playful, sweet, confident, funny, or romantic message ideas with adjustable boundaries.", "heart"),
        ("Translation", "Translate text between supported languages.", "character.bubble"),
        ("Calligraphy Studio", "Create decorative lettering, invitations, and greeting-card designs.", "signature"),
        ("Birthday & Holiday Manager", "Keep occasions organized and prepare personalized greetings.", "gift"),
        ("Handwriting & Signature Studio", "Explore handwriting styles and signature concepts.", "pencil.tip"),
        ("Fonts, Symbols & Themes", "Choose keyboard appearance and text styles.", "textformat")
    ]

    var body: some View {
        NavigationStack {
            List(features, id: \.0) { feature in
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
            .navigationTitle("AI Studio")
            .safeAreaInset(edge: .bottom) {
                Text("Feature hub foundation — AI provider connections and individual studio workflows are not connected yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
    }
}
