import GaugeCore
import SwiftUI

struct PopoverHeader: View {
    let store: MetricsStore
    let settings: GaugeSettings

    var body: some View {
        HStack(spacing: 8) {
            Text("Gauge")
                .font(.headline)
            ThermalBadge(level: store.snapshot.thermal)
            Spacer(minLength: 8)
            TimelineView(PopoverLayout.shared.timeline) { context in
                updated(now: context.date)
            }
        }
    }

    @ViewBuilder
    private func updated(now: Date) -> some View {
        if store.lastUpdate == nil {
            Text("waiting")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if LabelFormatter.isStale(lastUpdate: store.lastUpdate, now: now, interval: settings.interval) {
            Text("stale")
                .font(.caption)
                .foregroundStyle(.orange)
                .help("No new sample for over \(3 * settings.interval) s")
        } else {
            Text("updated \(LabelFormatter.ago(store.lastUpdate, now: now))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
