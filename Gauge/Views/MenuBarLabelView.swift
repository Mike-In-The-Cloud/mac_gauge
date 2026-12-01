import GaugeCore
import SwiftUI

struct MenuBarLabelView: View {
    @Bindable var store: MetricsStore

    var body: some View {
        Text(store.label)
            .monospacedDigit()
    }
}
