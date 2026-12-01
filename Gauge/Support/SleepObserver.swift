import AppKit
import GaugeCore

final class SleepObserver {
    private var tokens: [any NSObjectProtocol] = []

    init(sampler: Sampler) {
        let center = NSWorkspace.shared.notificationCenter
        tokens.append(center.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { _ in
            sampler.record(.sleep)
        })
        tokens.append(center.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            sampler.record(.wake)
        })
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        for token in tokens {
            center.removeObserver(token)
        }
    }
}
