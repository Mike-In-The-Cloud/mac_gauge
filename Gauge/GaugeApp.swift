import GaugeCore
import SwiftUI

@main
struct GaugeApp: App {
    @State private var session = GaugeSession()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: session.store)
        } label: {
            MenuBarLabelView(store: session.store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
private final class GaugeSession {
    let store: MetricsStore
    private let sampler: Sampler
    private let sleepObserver: SleepObserver

    init() {
        let store = MetricsStore()
        let sampler = Sampler()
        self.store = store
        self.sampler = sampler
        self.sleepObserver = SleepObserver(sampler: sampler)
        Task {
            await sampler.run { snapshot in
                Task {
                    await MainActor.run {
                        store.apply(snapshot)
                    }
                }
            }
        }
    }
}
