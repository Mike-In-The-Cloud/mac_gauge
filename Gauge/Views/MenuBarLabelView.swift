import GaugeCore
import SwiftUI

struct MenuBarLabelView: View {
    @Bindable var store: MetricsStore
    @Bindable var settings: GaugeSettings

    var body: some View {
        menuBarSentence
            .monospacedDigit()
    }

    /// Same characters as `LabelFormatter.menuBar`. Only the RAM segment is tinted.
    private var menuBarSentence: Text {
        let snapshot = store.snapshot
        let sentence = LabelFormatter.menuBar(snapshot)
        let ramValue = snapshot.memory.map {
            LabelFormatter.memoryPercent(used: $0.usedBytes, total: $0.totalBytes)
        } ?? "\u{2013}"
        let ramSegment = "RAM \(ramValue)"
        guard let range = sentence.range(of: ramSegment) else {
            return Text(sentence).foregroundStyle(Color.primary)
        }
        let prefix = String(sentence[..<range.lowerBound])
        let suffix = String(sentence[range.upperBound...])
        return Text(prefix).foregroundStyle(Color.primary)
            + Text(ramSegment).foregroundStyle(memoryPressureColor(snapshot.memory?.pressure))
            + Text(suffix).foregroundStyle(Color.primary)
    }
}
