import GaugeCore
import SwiftUI

extension PopoverView {
    func powerSection(stale: Bool) -> some View {
        let power = store.snapshot.power
        return metricSection(
            title: "Power",
            value: PowerText.watts(power.flatMap(MetricsStore.chartWatts)),
            valueColor: stale ? .secondary : .primary,
            history: store.powerHistory,
            domain: 0...max(10, store.powerHistory.max() ?? 0)
        ) {
            detailRow("CPU", PowerText.watts(power?.cpuWatts))
            detailRow("GPU", PowerText.watts(power?.gpuWatts))
            detailRow("Neural Engine", PowerText.watts(power?.aneWatts))
            detailRow("Memory", PowerText.watts(power?.dramWatts))
            detailRow("Whole Mac", PowerText.watts(power?.systemWatts))
            if let adapter = power?.adapterWatts, adapter > 0 {
                detailRow("Adapter", PowerText.watts(adapter))
            }
            detailRow("Battery", PowerText.battery(power?.batteryWatts))
        }
    }
}

enum PowerText {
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
