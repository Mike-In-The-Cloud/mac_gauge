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

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Open at login", isOn: $login.isOn)
                .onChange(of: login.isOn) { _, newValue in
                    login.setEnabled(newValue)
                }
                .help("Start Gauge automatically when you sign in to your Mac")
            LaunchAtLoginStatus(login: login)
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
