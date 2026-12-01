import GaugeCore
import SwiftUI

extension PopoverView {
    var powerSection: some View {
        let power = store.snapshot.power
        return metricSection(
            title: "Power",
            value: PowerText.total(power),
            valueColor: .primary,
            history: store.powerHistory,
            domain: 0...max(10, store.powerHistory.max() ?? 0)
        ) {
            detailRow("CPU", PowerText.watts(power?.cpuWatts))
            detailRow("GPU", PowerText.watts(power?.gpuWatts))
            detailRow("Battery", PowerText.battery(power?.batteryWatts))
        }
    }
}

enum PowerText {
    static func total(_ power: PowerSample?) -> String {
        guard let power, power.cpuWatts != nil || power.gpuWatts != nil else { return "\u{2013}" }
        return watts((power.cpuWatts ?? 0) + (power.gpuWatts ?? 0))
    }

    static func battery(_ value: Double?) -> String {
        guard let value else { return "\u{2013}" }
        if value > 0 { return "Charging \(watts(value))" }
        if value < 0 { return "Draining \(watts(-value))" }
        return "Idle"
    }

    static func watts(_ value: Double?) -> String {
        guard let value else { return "\u{2013}" }
        return String(format: "%.1f W", value)
    }
}
