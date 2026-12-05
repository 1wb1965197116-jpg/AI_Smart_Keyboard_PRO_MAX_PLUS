import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "sparkles")
                }

            CalendarSyncView()
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }

            KeyboardSetupView()
                .tabItem {
                    Label("Keyboard", systemImage: "keyboard")
                }

            FeatureHubView()
                .tabItem {
                    Label("AI Studio", systemImage: "wand.and.stars")
                }
        }
        .tint(.indigo)
    }
}

struct HomeView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("AI Smart Keyboard")
                            .font(.largeTitle.bold())
                        Text("PRO MAX PLUS")
                            .font(.headline)
                            .foregroundStyle(.indigo)
                        Text("Your writing, creativity, and calendar tools in one companion app.")
                            .foregroundStyle(.secondary)
                    }

                    NavigationLink {
                        CalendarSyncView()
                    } label: {
                        Label("Connect Apple Calendar", systemImage: "calendar.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    NavigationLink {
                        KeyboardSetupView()
                    } label: {
                        Label("Set up iPhone Keyboard", systemImage: "keyboard")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    NavigationLink {
                        DocumentToolsView()
                    } label: {
                        Label("Documents & Signatures", systemImage: "signature")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Included in this foundation", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                        Text("• Native iPhone keyboard extension")
                        Text("• Apple Calendar permission and event tools")
                        Text("• AI writing and smart-reply feature hub")
                        Text("• Birthday, holiday, and annual reminder manager")
                        Text("• Document AutoFill, PDF forms, and signature insertion")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .navigationTitle("Welcome")
        }
    }
}

struct KeyboardSetupView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Enable your keyboard") {
                    Label("Open iPhone Settings", systemImage: "gear")
                    Label("Go to General → Keyboard → Keyboards", systemImage: "keyboard")
                    Label("Tap Add New Keyboard", systemImage: "plus")
                    Label("Choose AI Smart Keyboard", systemImage: "checkmark")
                }

                Section("Enable saved-signature quick insert") {
                    Label("Open Settings → General → Keyboard → Keyboards", systemImage: "gear")
                    Label("Select AI Smart Keyboard", systemImage: "keyboard")
                    Label("Turn on Allow Full Access", systemImage: "checkmark.shield")
                    Text("Full Access is required for the keyboard extension to read the saved signature from the companion app's shared App Group. The current signature key only reads that saved value; it does not send typed text to a network service. iOS displays a permission warning because Full Access gives a keyboard broader capabilities. Enable it only if you are comfortable with that permission.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("App Group signing") {
                    Text("The companion app and keyboard extension must be signed by the same Apple Developer team with the App Group capability enabled. If Xcode reports an entitlement or provisioning error, register group.com.bhrservices.aismartkeyboard for your team and refresh the provisioning profiles.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Important") {
                    Text("Apple Calendar permission is requested inside this companion app, not inside the keyboard extension.")
                        .font(.footnote)
                }
            }
            .navigationTitle("Keyboard Setup")
        }
    }
}
