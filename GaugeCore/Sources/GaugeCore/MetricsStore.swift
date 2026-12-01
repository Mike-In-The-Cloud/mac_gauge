import Foundation
import Observation

@MainActor
@Observable
public final class MetricsStore {
    public private(set) var snapshot: Snapshot
    public private(set) var cpuHistory: [Double]
    public private(set) var memoryHistory: [Double]
    public private(set) var gpuHistory: [Double]
    public private(set) var fanHistory: [Double]
    /// CPU plus GPU watts.
    public private(set) var powerHistory: [Double]
    public private(set) var lastUpdate: Date?
    public static let historyCapacity = 60

    public var label: String { LabelFormatter.menuBar(snapshot) }

    public init() {
        snapshot = Snapshot()
        cpuHistory = []
        memoryHistory = []
        gpuHistory = []
        fanHistory = []
        powerHistory = []
    }

    public func apply(_ snapshot: Snapshot) {
        self.snapshot = snapshot
        lastUpdate = snapshot.timestamp
        if let fraction = snapshot.cpu?.busyFraction {
            cpuHistory = appended(fraction, to: cpuHistory)
        }
        if let memory = snapshot.memory, memory.totalBytes > 0 {
            let fraction = Double(memory.usedBytes) / Double(memory.totalBytes)
            memoryHistory = appended(fraction, to: memoryHistory)
        }
        if let fraction = snapshot.gpuBusyFraction {
            gpuHistory = appended(fraction, to: gpuHistory)
        }
        if let fans = snapshot.fans, let maxRPM = fans.map(\.actualRPM).max() {
            fanHistory = appended(maxRPM, to: fanHistory)
        }
        if let watts = snapshot.power.flatMap(Self.chartWatts) {
            powerHistory = appended(watts, to: powerHistory)
        }
    }

    /// Package watts, else system watts, else CPU plus GPU.
    public nonisolated static func chartWatts(_ power: PowerSample) -> Double? {
        if let package = power.packageWatts { return package }
        if let system = power.systemWatts { return system }
        guard power.cpuWatts != nil || power.gpuWatts != nil else { return nil }
        return (power.cpuWatts ?? 0) + (power.gpuWatts ?? 0)
    }

    private func appended(_ value: Double, to history: [Double]) -> [Double] {
        var history = history
        history.append(value)
        if history.count > Self.historyCapacity {
            history.removeFirst(history.count - Self.historyCapacity)
        }
        return history
    }
}
