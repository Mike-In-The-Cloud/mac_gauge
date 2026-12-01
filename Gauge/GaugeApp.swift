import GaugeCore
import SwiftUI

@main
struct GaugeApp: App {
    private let session = GaugeSession.shared

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: session.store, login: session.login)
        } label: {
            MenuBarLabelView(store: session.store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class GaugeSession {
    static let shared = GaugeSession()

    let store: MetricsStore
    let login = LaunchAtLoginModel()
    private let sampler: Sampler
    private let sleepObserver: SleepObserver

    private init() {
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
