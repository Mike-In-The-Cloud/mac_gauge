import GaugeCore
import Observation
import SwiftUI

/// The measured card height. A `ScrollView` has no ideal height, so without it the popover window collapses the cards to zero.
@MainActor
@Observable
final class PopoverLayout {
    static let shared = PopoverLayout()
    static let maxHeight: CGFloat = 640
    var contentHeight: CGFloat = 0
}

struct PopoverView: View {
    private let layout = PopoverLayout.shared

    @Bindable var store: MetricsStore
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
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    layout.contentHeight = height
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(layout.contentHeight, PopoverLayout.maxHeight))
            Divider()
            PopoverFooter(settings: settings)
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

            fansCard(stale: stale)
        }
    }

    /// Without a `domain`, a percent chart zooms to 20%, 50% or 100% to fit its values.
    func chart(
        _ key: String,
        _ values: [Double],
        domain: ClosedRange<Double>? = nil,
        color: Color,
        format: @escaping (Double) -> String
    ) -> HistoryChart {
        HistoryChart(
            key: key,
            values: values,
            domain: domain ?? 0...ChartScale.upperBound(for: values),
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

    private func percentText(_ fraction: Double?) -> String {
        fraction.map(LabelFormatter.percent) ?? "\u{2013}"
    }

    private func celsius(_ name: String) -> Double? {
        store.snapshot.temperatures?.first(where: { $0.name == name })?.celsius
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
