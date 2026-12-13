import SwiftUI
import LocalAuthentication

final class AuthGate: ObservableObject {
    @Published var isUnlocked = false

    func authenticate() {
        let ctx = LAContext()
        var error: NSError?

        // deviceOwnerAuthentication = Touch ID, or the macOS password as fallback
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // No authentication available on this Mac — let the user in
            DispatchQueue.main.async { self.isUnlocked = true }
            return
        }

        ctx.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: String(localized: "access your tokens and environment variables")
        ) { success, _ in
            DispatchQueue.main.async { self.isUnlocked = success }
        }
    }

    func lock() {
        isUnlocked = false
    }
}

struct LockScreen: View {
    let onAuth: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 60))
                .foregroundStyle(.tint)

            Text("Env Redactor")
                .font(.largeTitle)
                .fontWeight(.semibold)

            Text("Confirm your identity to continue")
                .foregroundStyle(.secondary)

            Button("Unlock", action: onAuth)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: [])
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear(perform: onAuth)
    }
}

struct VaultErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.lock.fill")
                .font(.system(size: 52))
                .foregroundStyle(.orange)
            Text("Your data could not be unlocked")
                .font(.title2)
                .fontWeight(.semibold)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .frame(maxWidth: 520)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
