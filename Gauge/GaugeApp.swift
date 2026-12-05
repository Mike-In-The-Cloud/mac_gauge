import GaugeCore
import SwiftUI

@main
struct GaugeApp: App {
    private let session = GaugeSession.shared

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: session.store, settings: session.settings)
        } label: {
            MenuBarLabelView(store: session.store, settings: session.settings)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(settings: session.settings, store: session.store, login: session.login)
        }
    }
}

@MainActor
final class GaugeSession {
    static let shared = GaugeSession()

    let store: MetricsStore
    let login = LaunchAtLoginModel()
    let settings = GaugeSettings()
    private let sampler: Sampler
    private let sleepObserver: SleepObserver

    private init() {
        let store = MetricsStore()
        let sampler = Sampler()
        self.store = store
        self.sampler = sampler
        self.sleepObserver = SleepObserver(sampler: sampler)
        watchInterval()
        let interval = Duration.seconds(settings.interval)
        Task {
            await sampler.setInterval(interval)
            await sampler.run { snapshot in
                Task {
                    await MainActor.run {
                        store.apply(snapshot)
                    }
                }
            }
        }
    }

    /// Re-arms after every change, because observation tracking fires once.
    private func watchInterval() {
        withObservationTracking {
            _ = settings.interval
        } onChange: {
            Task { @MainActor in
                let session = GaugeSession.shared
                await session.sampler.setInterval(.seconds(session.settings.interval))
                session.watchInterval()
            }
        }
    }
}
