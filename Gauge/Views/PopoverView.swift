import Charts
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
            metricSection(
                title: "CPU",
                value: percentText(store.snapshot.cpu?.busyFraction),
                valueColor: stale ? .secondary : .primary,
                history: store.cpuHistory,
                domain: 0...1
            ) {
                detailRow("Temperature", temperature("CPU"))
                if let clusters = store.snapshot.cpu?.clusters {
                    ForEach(Array(clusters.enumerated()), id: \.offset) { _, cluster in
                        detailRow(cluster.name, percentText(cluster.busyFraction))
                    }
                }
            }

            metricSection(
                title: "Memory",
                value: memoryPercent,
                valueColor: stale ? .secondary : memoryPressureColor(store.snapshot.memory?.pressure),
                history: store.memoryHistory,
                domain: 0...1
            ) {
                detailRow("Temperature", temperature("Memory"))
                detailRow("Used", ramDetail)
                detailRow("Compressed", memoryBytes(\.compressedBytes))
                detailRow("Swap", memoryBytes(\.swapUsedBytes))
            }

            metricSection(
                title: "GPU",
                value: percentText(store.snapshot.gpuBusyFraction),
                valueColor: stale ? .secondary : .primary,
                history: store.gpuHistory,
                domain: 0...1
            ) {
                detailRow("Temperature", temperature("GPU"))
            }

            powerSection(stale: stale)

            metricSection(
                title: "Fans",
                value: fanSummary,
                valueColor: stale ? .secondary : .primary,
                history: store.fanHistory,
                domain: fanDomain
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

    @ViewBuilder
    func metricSection<Details: View>(
        title: String,
        value: String,
        valueColor: Color,
        history: [Double],
        domain: ClosedRange<Double>,
        @ViewBuilder details: () -> Details
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(value)
                    .font(.title3.monospacedDigit().weight(.medium))
                    .foregroundStyle(valueColor)
            }
            details()
            HistoryChart(values: history, domain: domain, color: valueColor)
        }
        .padding(10)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.caption.monospacedDigit())
        }
    }

    private func percentText(_ fraction: Double?) -> String {
        fraction.map(LabelFormatter.percent) ?? "\u{2013}"
    }

    private func temperature(_ name: String) -> String {
        guard let reading = store.snapshot.temperatures?.first(where: { $0.name == name }) else {
            return "\u{2013}"
        }
        return "\(Int(reading.celsius.rounded()))°"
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

private struct HistoryChart: View {
    let values: [Double]
    let domain: ClosedRange<Double>
    let color: Color

    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { sample in
            AreaMark(
                x: .value("Sample", sample.offset),
                yStart: .value("Baseline", domain.lowerBound),
                yEnd: .value("Value", sample.element)
            )
            .foregroundStyle(color.opacity(0.18))
            LineMark(
                x: .value("Sample", sample.offset),
                y: .value("Value", sample.element)
            )
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: 1.5))
        }
        .chartYScale(domain: domain)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartPlotStyle { plot in
            plot.background(Color.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .frame(height: 52)
        .accessibilityLabel("Last two minutes")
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
