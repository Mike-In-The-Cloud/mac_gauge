import AppKit
import GaugeCore
import SwiftUI

struct PopoverFooter: View {
    let login: LaunchAtLoginModel
    let settings: GaugeSettings

    private static let activityMonitor = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(LabelFormatter.historyWindow(samples: MetricsStore.historyCapacity, interval: settings.interval))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                LaunchAtLoginToggle(login: login, compact: true)
                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .simultaneousGesture(TapGesture().onEnded {
                    NSApp.activate(ignoringOtherApps: true)
                })
                .help("Settings")
                Button {
                    NSWorkspace.shared.openApplication(at: Self.activityMonitor, configuration: .init())
                } label: {
                    Image(systemName: "waveform.path.ecg")
                }
                .help("Open Activity Monitor")
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .keyboardShortcut("q")
                .help("Quit Gauge")
            }
            .buttonStyle(.borderless)
            LaunchAtLoginStatus(login: login)
        }
    }
}
