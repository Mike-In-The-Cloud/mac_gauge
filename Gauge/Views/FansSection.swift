import GaugeCore
import SwiftUI

extension PopoverView {
    @ViewBuilder
    func fansCard(stale: Bool) -> some View {
        let fans = store.snapshot.fans ?? []
        if store.snapshot.fans?.isEmpty == true {
            EmptyView()
        } else if fans.allSatisfy({ $0.actualRPM == 0 }) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Theme.fans)
                    .frame(width: 7, height: 7)
                Text("Fans")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(stoppedSummary(fans))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .cardBackground()
        } else {
            MetricCard(
                title: "Fans",
                color: Theme.fans,
                value: LabelFormatter.fanToken(fans),
                stale: stale,
                chart: chart("Fans", store.fanHistory, domain: fanDomain, color: Theme.fans, format: ChartFormat.rpm),
                collapsed: settings.isCollapsed(.fans),
                onToggle: { settings.toggleCollapsed(.fans) }
            ) {
                ForEach(fans, id: \.index) { fan in
                    FanMeter(fan: fan)
                }
            }
        }
    }

    private func stoppedSummary(_ fans: [FanReading]) -> String {
        guard store.snapshot.fans != nil else { return "\u{2013}" }
        guard let maximum = fans.compactMap(\.maximumRPM).max() else { return "off" }
        return "off \u{00B7} max \(Int(maximum.rounded())) rpm"
    }

    /// Keep a spinning fan inside its own maximum.
    private var fanDomain: ClosedRange<Double> {
        let rated = store.snapshot.fans?.compactMap(\.maximumRPM).max() ?? 0
        let seen = store.fanHistory.max() ?? 0
        return 0...max(rated, seen, 1)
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
