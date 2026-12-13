import SwiftUI

@main
struct EnvRedactorApp: App {
    @StateObject private var store = ProjectStore()
    @StateObject private var auth = AuthGate()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup("Env Redactor") {
            Group {
                if let error = store.loadError {
                    VaultErrorView(message: error)
                } else if auth.isUnlocked || AppMode.isDemo {
                    ContentView()
                        .environmentObject(store)
                } else {
                    LockScreen { auth.authenticate() }
                }
            }
            .frame(minWidth: 920, minHeight: 600)
            .onChange(of: scenePhase) { phase in
                switch phase {
                case .background:
                    auth.lock()
                case .active where !auth.isUnlocked && !AppMode.isDemo:
                    auth.authenticate()
                default:
                    break
                }
            }
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New project") {
                    NotificationCenter.default.post(name: .envRequestNewProject, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let envRequestNewProject = Notification.Name("envRequestNewProject")
}
