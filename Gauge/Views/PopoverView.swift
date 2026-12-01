import Charts
import GaugeCore
import SwiftUI

struct PopoverView: View {
    @Bindable var store: MetricsStore
    var login: LaunchAtLoginModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Gauge")
                .font(.headline)

            if let clusters = store.snapshot.cpu?.clusters {
                ForEach(Array(clusters.enumerated()), id: \.offset) { _, cluster in
                    HStack {
                        Text(cluster.name)
                        Spacer(minLength: 8)
                        Text(percentText(cluster.busyFraction))
                            .monospacedDigit()
                    }
                }
            }

            Text(ramText)
                .monospacedDigit()
                .foregroundStyle(memoryPressureColor(store.snapshot.memory?.pressure))

            sparkline("CPU", store.cpuHistory)
            sparkline("RAM", store.memoryHistory)
            sparkline("GPU", store.gpuHistory)
            sparkline("Fan", store.fanHistory)

            if let fans = store.snapshot.fans {
                ForEach(fans, id: \.index) { fan in
                    fanBlock(fan)
                }
            }

            Divider()
            LaunchAtLoginToggle(login: login)
        }
        .padding()
        .frame(minWidth: 260)
    }

    private var ramText: String {
        guard let memory = store.snapshot.memory else {
            return "RAM \u{2013}"
        }
        return "RAM \(LabelFormatter.gigabytes(memory.usedBytes))"
    }

    private func percentText(_ fraction: Double?) -> String {
        fraction.map(LabelFormatter.percent) ?? "\u{2013}"
    }

    @ViewBuilder
    private func sparkline(_ title: String, _ values: [Double]) -> some View {
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Chart(historySamples(values)) { sample in
                    LineMark(
                        x: .value("Sample", sample.id),
                        y: .value(title, sample.value)
                    )
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            }
        }
    }

    private func historySamples(_ values: [Double]) -> [HistorySample] {
        values.enumerated().map { HistorySample(id: $0.offset, value: $0.element) }
    }

    private func fanBlock(_ fan: FanReading) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Fan \(fan.index)")
            fanRow("Actual", rpmText(fan.actualRPM))
            fanRow("Target", optionalRPM(fan.targetRPM))
            fanRow("Min", optionalRPM(fan.minimumRPM))
            fanRow("Max", optionalRPM(fan.maximumRPM))
        }
    }

    private func fanRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Text(value)
                .monospacedDigit()
        }
    }

    private func rpmText(_ rpm: Double) -> String {
        if rpm == 0 {
            return "off"
        }
        return "\(Int(rpm.rounded())) rpm"
    }

    private func optionalRPM(_ rpm: Double?) -> String {
        guard let rpm else { return "\u{2013}" }
        return "\(Int(rpm.rounded())) rpm"
    }
}

private struct HistorySample: Identifiable {
    let id: Int
    let value: Double
}

func memoryPressureColor(_ pressure: MemoryPressure?) -> Color {
    switch pressure {
    case .warning:
        Color.orange
    case .critical:
        Color.red
    case .normal, nil:
        Color.primary
    }
}
