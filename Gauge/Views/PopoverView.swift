import GaugeCore
import SwiftUI

struct PopoverView: View {
    @Bindable var store: MetricsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Gauge")
                .font(.headline)
            Text(store.label)
                .font(.body.monospacedDigit())
            Divider()
            LaunchAtLoginToggle()
        }
        .padding()
        .frame(minWidth: 260)
    }
}
