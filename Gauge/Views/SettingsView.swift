import AppKit
import GaugeCore
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: GaugeSettings
    let store: MetricsStore
    let login: LaunchAtLoginModel

    var body: some View {
        Form {
            Section("General") {
                LaunchAtLoginToggle(login: login)
            }
            Section("Menu bar") {
                ForEach(orderedSegments, id: \.self, content: segmentRow)
            }
            Section("Style") {
                Picker("Style", selection: $settings.menuBarStyle) {
                    ForEach(MenuBarStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section("Updates") {
                Picker("Interval", selection: $settings.interval) {
                    ForEach(GaugeSettings.intervals, id: \.self) { Text("\($0) s").tag($0) }
                }
            }
            Section("Temperature") {
                Picker("Unit", selection: $settings.temperatureUnit) {
                    ForEach(TemperatureUnit.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { NSApp.activate(ignoringOtherApps: true) }
    }

    /// Shown segments in menu bar order, then hidden ones.
    private var orderedSegments: [MenuBarSegment] {
        settings.menuBarSegments + MenuBarSegment.allCases.filter { !settings.isShown($0) }
    }

    private func segmentRow(_ segment: MenuBarSegment) -> some View {
        let index = settings.menuBarSegments.firstIndex(of: segment)
        let unavailable = segment == .fans && store.snapshot.fans?.isEmpty == true
        return HStack {
            Toggle(isOn: Binding(
                get: { !unavailable && settings.isShown(segment) },
                set: { _ in settings.toggle(segment) }
            )) {
                Label(segment.title, systemImage: segment.symbol)
                    .foregroundStyle(unavailable ? .secondary : .primary)
            }
            .disabled(unavailable)
            if unavailable {
                Text("No fans on this Mac")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                settings.move(segment, by: -1)
            } label: {
                Image(systemName: "chevron.up")
            }
            .disabled(unavailable || index == nil || index == 0)
            .accessibilityLabel("Move \(segment.title) earlier")
            Button {
                settings.move(segment, by: 1)
            } label: {
                Image(systemName: "chevron.down")
            }
            .disabled(unavailable || index.map { $0 == settings.menuBarSegments.count - 1 } ?? true)
            .accessibilityLabel("Move \(segment.title) later")
        }
        .buttonStyle(.borderless)
    }
}
