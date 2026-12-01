import Charts
import GaugeCore
import Observation
import SwiftUI

@MainActor
@Observable
final class ChartHover {
    var index: Int?
}

/// One `ChartHover` per chart, so hover survives the chart being rebuilt every second.
@MainActor
enum ChartHoverStore {
    private static var hovers: [String: ChartHover] = [:]

    static func hover(for key: String) -> ChartHover {
        if let hover = hovers[key] { return hover }
        let hover = ChartHover()
        hovers[key] = hover
        return hover
    }
}

struct HistoryChart: View {
    let values: [Double]
    let domain: ClosedRange<Double>
    let color: Color
    /// Seconds between samples.
    let interval: Int
    let format: (Double) -> String
    let hover: ChartHover

    init(
        key: String,
        values: [Double],
        domain: ClosedRange<Double>,
        color: Color,
        interval: Int,
        format: @escaping (Double) -> String
    ) {
        self.values = values
        self.domain = domain
        self.color = color
        self.interval = interval
        self.format = format
        hover = ChartHoverStore.hover(for: key)
    }

    var body: some View {
        let hovered = hover.index.flatMap { values.indices.contains($0) ? $0 : nil }
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { sample in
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
            if let hovered {
                RuleMark(x: .value("Sample", hovered))
                    .foregroundStyle(Color.primary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartYScale(domain: domain)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartPlotStyle { plot in
            plot.background(Color.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        track(phase, proxy: proxy, geo: geo)
                    }
            }
        }
        .overlay(alignment: .topTrailing) {
            caption(hovered.map(readout) ?? values.max().map { "max \(format($0))" })
        }
        .frame(height: 24)
        .accessibilityLabel("History")
    }

    private func caption(_ text: String?) -> some View {
        Text(text ?? "")
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .padding(.top, 1)
            .allowsHitTesting(false)
    }

    private func readout(_ index: Int) -> String {
        let seconds = (values.count - 1 - index) * interval
        let when = seconds == 0 ? "now" : "-\(seconds) s"
        return "\(format(values[index])) \u{00B7} \(when)"
    }

    private func track(_ phase: HoverPhase, proxy: ChartProxy, geo: GeometryProxy) {
        var index: Int?
        if case .active(let location) = phase, !values.isEmpty, let plot = proxy.plotFrame {
            let x = location.x - geo[plot].origin.x
            if let value = proxy.value(atX: x, as: Double.self) {
                index = min(max(Int(value.rounded()), 0), values.count - 1)
            }
        }
        if hover.index != index {
            hover.index = index
        }
    }
}
