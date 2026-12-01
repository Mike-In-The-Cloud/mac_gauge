import GaugeCore
import SwiftUI

@main
struct GaugeApp: App {
    @State private var store = MetricsStore()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            MenuBarLabelView(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}
