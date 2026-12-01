import ServiceManagement
import SwiftUI

struct LaunchAtLoginToggle: View {
    @State private var isOn = SMAppService.mainApp.status == .enabled
    @State private var serviceStatus = SMAppService.mainApp.status
    @State private var statusMessage: String?

    private static let approvalCaption = "Allow in System Settings \u{2192} General \u{2192} Login Items"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Launch at login", isOn: $isOn)
                .onChange(of: isOn) { _, newValue in
                    setLaunchAtLogin(newValue)
                }
            if serviceStatus == .requiresApproval {
                Text(Self.approvalCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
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
