import SwiftUI

@main
struct AISmartKeyboardApp: App {
    var body: some Scene { WindowGroup { SettingsView() } }
}

struct SettingsView: View {
    @State private var backend = SharedConfiguration.defaults?.string(forKey: SharedConfiguration.backendKey) ?? ""
    @State private var message = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Backend") {
                    TextField("https://your-server.example", text: $backend)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Save backend URL") {
                        guard SharedConfiguration.endpoint(from: backend) != nil else {
                            message = "Enter a valid HTTPS server URL without a query or fragment."; return
                        }
                        guard let defaults = SharedConfiguration.defaults else {
                            message = "App Group unavailable. Check signing and capabilities."; return
                        }
                        defaults.set(backend.trimmingCharacters(in: .whitespacesAndNewlines), forKey: SharedConfiguration.backendKey)
                        message = "Saved. Open the keyboard to use it."
                    }
                    Text(message).foregroundStyle(.secondary)
                }
                Section("Enable the keyboard") {
                    Text("In iPhone Settings, add Smart Keyboard under General > Keyboard > Keyboards. Turn on Allow Full Access for network requests and shared settings. The system may not show third-party keyboards in secure fields.")
                }
                Section("Privacy") {
                    Text("When you request a rewrite, only the selected text or text you type into the keyboard's AI input is sent to your configured backend and AI provider. Do not submit passwords or other sensitive information.")
                }
            }.navigationTitle("AI Smart Keyboard")
        }
    }
}
