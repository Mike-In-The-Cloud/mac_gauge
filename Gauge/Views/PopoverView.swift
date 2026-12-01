import GaugeCore
import SwiftUI

struct PopoverView: View {
    @Bindable var store: MetricsStore
    var login: LaunchAtLoginModel
    @Bindable var settings: GaugeSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PopoverHeader(store: store, settings: settings)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 10)
            ScrollView {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    cards(stale: LabelFormatter.isStale(
                        lastUpdate: store.lastUpdate,
                        now: context.date,
                        interval: settings.interval
                    ))
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 640)
            Divider()
            PopoverFooter(login: login, settings: settings)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        }
        .frame(width: 320)
    }

    private func cards(stale: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MetricCard(
                title: "CPU",
                color: Theme.cpu,
                value: percentText(store.snapshot.cpu?.busyFraction),
                celsius: celsius("CPU"),
                unit: settings.temperatureUnit,
                stale: stale,
                chart: chart("CPU", store.cpuHistory, color: Theme.cpu, format: ChartFormat.percent)
            ) {
                if let clusters = store.snapshot.cpu?.clusters {
                    ForEach(Array(clusters.enumerated()), id: \.offset) { _, cluster in
                        ClusterBar(name: cluster.name, fraction: cluster.busyFraction)
                    }
                }
            }

            MetricCard(
                title: "Memory",
                color: Theme.memory,
                value: memoryPercent,
                valueColor: memoryPressureColor(store.snapshot.memory?.pressure),
                celsius: celsius("Memory"),
                unit: settings.temperatureUnit,
                stale: stale,
                chart: chart("Memory", store.memoryHistory, color: Theme.memory, format: ChartFormat.percent)
            ) {
                detailRow("Used", ramDetail)
                detailRow("Compressed", memoryBytes(\.compressedBytes))
                detailRow("Swap", memoryBytes(\.swapUsedBytes))
            }

            MetricCard(
                title: "GPU",
                color: Theme.gpu,
                value: percentText(store.snapshot.gpuBusyFraction),
                celsius: celsius("GPU"),
                unit: settings.temperatureUnit,
                stale: stale,
                chart: chart("GPU", store.gpuHistory, color: Theme.gpu, format: ChartFormat.percent)
            ) {}

            powerCard(stale: stale)

            MetricCard(
                title: "Fans",
                color: Theme.fans,
                value: fanSummary,
                stale: stale,
                chart: chart("Fans", store.fanHistory, domain: fanDomain, color: Theme.fans, format: ChartFormat.rpm)
            ) {
                if let fans = store.snapshot.fans, !fans.isEmpty {
                    ForEach(fans, id: \.index) { fan in
                        FanMeter(fan: fan)
                    }
                } else {
                    detailRow("Fans", "\u{2013}")
                }
            }
        }
    }

    func chart(
        _ key: String,
        _ values: [Double],
        domain: ClosedRange<Double> = 0...1,
        color: Color,
        format: @escaping (Double) -> String
    ) -> HistoryChart {
        HistoryChart(
            key: key,
            values: values,
            domain: domain,
            color: color,
            interval: settings.interval,
            format: format
        )
    }

    private var memoryPercent: String {
        guard let memory = store.snapshot.memory else { return "\u{2013}" }
        return LabelFormatter.memoryPercent(used: memory.usedBytes, total: memory.totalBytes)
    }

    private var ramDetail: String {
        guard let memory = store.snapshot.memory else { return "\u{2013}" }
        return LabelFormatter.memoryUsage(used: memory.usedBytes, total: memory.totalBytes)
    }

    private func memoryBytes(_ field: KeyPath<MemorySample, UInt64>) -> String {
        guard let memory = store.snapshot.memory else { return "\u{2013}" }
        return LabelFormatter.gigabytesDetail(memory[keyPath: field])
    }

    private var fanSummary: String {
        guard let fans = store.snapshot.fans else { return "\u{2013}" }
        if fans.isEmpty || fans.allSatisfy({ $0.actualRPM == 0 }) { return "off" }
        let fastest = fans.map(\.actualRPM).max() ?? 0
        return "\(Int(fastest.rounded())) rpm"
    }

    /// Keep a stopped fan as a flat line at the bottom, and a spinning fan inside its own maximum.
    private var fanDomain: ClosedRange<Double> {
        let rated = store.snapshot.fans?.compactMap(\.maximumRPM).max() ?? 0
        let seen = store.fanHistory.max() ?? 0
        return 0...max(rated, seen, 1)
    }

    private func percentText(_ fraction: Double?) -> String {
        fraction.map(LabelFormatter.percent) ?? "\u{2013}"
    }

    private func celsius(_ name: String) -> Double? {
        store.snapshot.temperatures?.first(where: { $0.name == name })?.celsius
    }
}

private struct FanMeter: View {
    let fan: FanReading

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Fan \(fan.index)")
                    .font(.caption.weight(.medium))
                Spacer(minLength: 8)
                Text(speed(fan.actualRPM))
                    .font(.caption.monospacedDigit().weight(.semibold))
            }
            GeometryReader { geo in
                let width = geo.size.width
                let scale = max(fan.maximumRPM ?? 0, fan.actualRPM, 1)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    if let minimum = fan.minimumRPM {
                        let start = CGFloat(minimum / scale) * width
                        Capsule()
                            .fill(Color.primary.opacity(0.16))
                            .frame(width: max(width - start, 0))
                            .offset(x: start)
                    }
                    Circle()
                        .fill(Color.primary)
                        .frame(width: 8, height: 8)
                        .offset(x: markerX(in: width, scale: scale))
                }
            }
            .frame(height: 10)
            HStack {
                Text("min \(rpm(fan.minimumRPM))")
                Spacer(minLength: 4)
                Text("target \(speed(fan.targetRPM))")
                Spacer(minLength: 4)
                Text("max \(rpm(fan.maximumRPM))")
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func markerX(in width: CGFloat, scale: Double) -> CGFloat {
        let fraction = min(max(fan.actualRPM / scale, 0), 1)
        return fraction * max(width - 8, 0)
    }

    /// A stopped fan or a zero target reads as off. A missing reading is a dash.
    private func speed(_ rpm: Double?) -> String {
        guard let rpm else { return "\u{2013}" }
        return rpm == 0 ? "off" : "\(Int(rpm.rounded())) rpm"
    }

    private func rpm(_ value: Double?) -> String {
        guard let value else { return "\u{2013}" }
        return "\(Int(value.rounded()))"
    }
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
