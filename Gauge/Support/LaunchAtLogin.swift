import Observation
import ServiceManagement
import SwiftUI

@MainActor
@Observable
final class LaunchAtLoginModel {
    var isOn: Bool
    var serviceStatus: SMAppService.Status
    var statusMessage: String?

    init() {
        let status = SMAppService.mainApp.status
        isOn = status == .enabled
        serviceStatus = status
    }

    func setEnabled(_ on: Bool) {
        let service = SMAppService.mainApp
        do {
            if on {
                try service.register()
            } else {
                try service.unregister()
            }
            statusMessage = nil
        } catch {
            statusMessage = error.localizedDescription
            isOn = service.status == .enabled
        }
        serviceStatus = service.status
    }
}

struct LaunchAtLoginToggle: View {
    @Bindable var login: LaunchAtLoginModel
    /// A small switch with a short label and no status captions; pair it with `LaunchAtLoginStatus`.
    var compact = false

    var body: some View {
        if compact {
            toggle("Login")
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.caption)
                .help("Launch Gauge at login")
        } else {
            VStack(alignment: .leading, spacing: 4) {
                toggle("Launch at login")
                LaunchAtLoginStatus(login: login)
            }
        }
    }

    private func toggle(_ title: String) -> some View {
        Toggle(title, isOn: $login.isOn)
            .onChange(of: login.isOn) { _, newValue in
                login.setEnabled(newValue)
            }
    }
}

struct LaunchAtLoginStatus: View {
    let login: LaunchAtLoginModel

    private static let approvalCaption = "Allow in System Settings \u{2192} General \u{2192} Login Items"

    var body: some View {
        Group {
            if login.serviceStatus == .requiresApproval {
                Text(Self.approvalCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let statusMessage = login.statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
