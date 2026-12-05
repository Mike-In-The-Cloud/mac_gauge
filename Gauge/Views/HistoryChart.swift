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
        GeometryReader { geo in
            let points = points(in: geo.size)
            ZStack {
                Color.primary.opacity(0.05)
                Path { path in
                    guard let first = points.first, let last = points.last else { return }
                    path.move(to: CGPoint(x: first.x, y: geo.size.height))
                    points.forEach { path.addLine(to: $0) }
                    path.addLine(to: CGPoint(x: last.x, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(color.opacity(0.18))
                Path { $0.addLines(points) }
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                if let hovered {
                    Path { path in
                        path.move(to: CGPoint(x: points[hovered].x, y: 0))
                        path.addLine(to: CGPoint(x: points[hovered].x, y: geo.size.height))
                    }
                    .stroke(Color.primary.opacity(0.5), lineWidth: 1)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                track(phase, width: geo.size.width)
            }
        }
        .overlay(alignment: .topTrailing) {
            caption(hovered.map(readout) ?? values.max().map { "max \(format($0))" })
        }
        .frame(height: 44)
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
        let when = seconds == 0 ? "now" : "\u{2212}\(seconds) s"
        return "\(format(values[index])) \u{00B7} \(when)"
    }

    private func points(in size: CGSize) -> [CGPoint] {
        let span = domain.upperBound - domain.lowerBound
        let step = values.count > 1 ? size.width / CGFloat(values.count - 1) : 0
        return values.enumerated().map { offset, value in
            let clamped = min(max(value, domain.lowerBound), domain.upperBound)
            let fraction = span > 0 ? (clamped - domain.lowerBound) / span : 0
            return CGPoint(x: CGFloat(offset) * step, y: size.height * (1 - fraction))
        }
    }

    private func track(_ phase: HoverPhase, width: CGFloat) {
        var index: Int?
        if case .active(let location) = phase, !values.isEmpty, width > 0 {
            let position = location.x / width * CGFloat(values.count - 1)
            index = min(max(Int(position.rounded()), 0), values.count - 1)
        }
        if hover.index != index {
            hover.index = index
        }
    }
}
