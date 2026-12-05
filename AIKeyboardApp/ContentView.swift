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

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Included in this foundation", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                        Text("• Native iPhone keyboard extension")
                        Text("• Apple Calendar permission and event tools")
                        Text("• AI writing and smart-reply feature hub")
                        Text("• Birthday and holiday feature starting point")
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

                Section("Optional full access") {
                    Text("The keyboard can type without Full Access. Some future online AI features may require Full Access so the extension can communicate with its companion service. Review Apple's permission prompt carefully before enabling it.")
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
