import GaugeCore
import SwiftUI

struct MetricCard<Details: View>: View {
    let title: String
    let color: Color
    let value: String
    var valueColor: Color = .primary
    var celsius: Double?
    var unit: TemperatureUnit = .celsius
    /// Grey out the headline and temperature when samples stopped arriving.
    var stale = false
    var chart: HistoryChart?
    /// Show only the header line.
    var collapsed = false
    /// Clicking the header line calls this; nil makes the header inert.
    var onToggle: (() -> Void)?
    @ViewBuilder var details: Details

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    if onToggle != nil {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(collapsed ? 0 : 90))
                    }
                }
                Spacer(minLength: 8)
                Text(value)
                    .font(.title3.monospacedDigit().weight(.medium))
                    .foregroundStyle(stale ? .secondary : valueColor)
                if let celsius {
                    Text(LabelFormatter.temperature(celsius, unit: unit))
                        .font(.caption.monospaced())
                        .foregroundStyle(stale ? .secondary : Theme.warning(celsius: celsius))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { onToggle?() }
            .accessibilityAddTraits(onToggle == nil ? [] : .isButton)
            .accessibilityHint(onToggle == nil ? "" : collapsed ? "Expands the card" : "Collapses the card")
            if !collapsed {
                if let chart {
                    chart
                }
                details
            }
        }
        .cardBackground()
    }
}

extension View {
    func cardBackground() -> some View {
        padding(10)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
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

struct ClusterBar: View {
    let name: String
    let fraction: Double?

    var body: some View {
        HStack(spacing: 8) {
            Text(name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 84, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(Theme.cpu)
                        .frame(width: geo.size.width * min(max(fraction ?? 0, 0), 1))
                }
            }
            .frame(height: 4)
            Text(fraction.map(LabelFormatter.percent) ?? "\u{2013}")
                .font(.caption.monospacedDigit())
                .frame(width: 36, alignment: .trailing)
        }
    }
}

enum ChartFormat {
    static func percent(_ value: Double) -> String { LabelFormatter.percent(value) }
    static func watts(_ value: Double) -> String { String(format: "%.1f W", value) }
    static func rpm(_ value: Double) -> String { "\(Int(value.rounded())) rpm" }
}
