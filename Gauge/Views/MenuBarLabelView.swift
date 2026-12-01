import GaugeCore
import SwiftUI

struct MenuBarLabelView: View {
    @Bindable var store: MetricsStore
    @Bindable var settings: GaugeSettings

    var body: some View {
        label
            .monospacedDigit()
    }

    /// One `Text`, because a MenuBarExtra label may show only the first view of a stack.
    /// Same characters as `LabelFormatter.menuBar(_:segments:style:unit:)`. Only the RAM value is tinted.
    private var label: Text {
        let segments = settings.menuBarSegments
        guard !segments.isEmpty else {
            return Text(Image(systemName: "gauge.medium"))
        }
        let separator = settings.menuBarStyle == .text ? " \u{00B7} " : "  "
        return segments.map(segmentText).enumerated().reduce(Text(verbatim: "")) { label, item in
            item.offset == 0 ? item.element : Text("\(label)\(separator)\(item.element)")
        }
    }

    private func segmentText(_ segment: MenuBarSegment) -> Text {
        let snapshot = store.snapshot
        let value = LabelFormatter.menuBarValue(segment, snapshot, unit: settings.temperatureUnit)
        let color = segment == .memory ? memoryPressureColor(snapshot.memory?.pressure) : Color.primary
        let valueText = Text(verbatim: value).foregroundStyle(color)
        switch settings.menuBarStyle {
        case .icons:
            return Text("\(Image(systemName: segment.symbol)) \(valueText)")
        case .text:
            return Text("\(LabelFormatter.menuBarName(segment)) \(valueText)")
        }
    }
}
