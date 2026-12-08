import AppKit
import SwiftUI

struct PermissionView: View {
    let denied: Bool
    let onAllow: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist").font(.system(size: 28)).foregroundStyle(.secondary)
            Text("Glance needs access to Reminders").font(.headline)
            Text(denied
                 ? "Access is turned off. Allow Glance in System Settings → Privacy & Security → Reminders."
                 : "Your tasks stay in Apple Reminders, so they sync with your iPhone.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if denied {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")!)
                }
            } else {
                Button("Allow Access", action: onAllow).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
