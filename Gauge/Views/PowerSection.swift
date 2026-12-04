import GaugeCore
import SwiftUI

extension PopoverView {
    func powerCard(stale: Bool) -> some View {
        let power = store.snapshot.power
        return MetricCard(
            title: "Power",
            color: Theme.power,
            value: PowerText.watts(power.flatMap(MetricsStore.chartWatts)),
            stale: stale,
            chart: chart(
                "Power",
                store.powerHistory,
                domain: 0...ChartScale.upperBound(
                    for: store.powerHistory,
                    steps: [5, 10, 20, 50, 100, max(100, store.powerHistory.max() ?? 0)]
                ),
                color: Theme.power,
                format: ChartFormat.watts
            ),
            collapsed: settings.isCollapsed(.power),
            onToggle: { settings.toggleCollapsed(.power) }
        ) {
            if let flow = power.flatMap(LabelFormatter.powerFlow) {
                Text(flow)
                    .font(.caption.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            detailRow("CPU", PowerText.watts(power?.cpuWatts))
            detailRow("GPU", PowerText.watts(power?.gpuWatts))
            Text("Neural Engine \(PowerText.watts(power?.aneWatts)) \u{00B7} Memory \(PowerText.watts(power?.dramWatts))")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

enum PowerText {
    static func watts(_ value: Double?) -> String {
        guard let value else { return "\u{2013}" }
        return String(format: "%.1f W", value)
    }
}
