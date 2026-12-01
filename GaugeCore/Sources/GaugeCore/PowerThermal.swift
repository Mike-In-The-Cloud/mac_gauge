import Foundation

public struct PowerSample: Sendable, Equatable {
    public var cpuWatts: Double?
    public var gpuWatts: Double?
    /// Positive while charging, negative while draining.
    public var batteryWatts: Double?

    public init(cpuWatts: Double? = nil, gpuWatts: Double? = nil, batteryWatts: Double? = nil) {
        self.cpuWatts = cpuWatts
        self.gpuWatts = gpuWatts
        self.batteryWatts = batteryWatts
    }
}

public enum ThermalLevel: String, Sendable, Equatable {
    case nominal, fair, serious, critical
}

public protocol PowerReadingSource: Sendable {
    func read() throws -> PowerSample
    func reset()
}

public protocol ThermalReadingSource: Sendable {
    func read() throws -> ThermalLevel
    func reset()
}

extension PowerReadingSource {
    public func reset() {}
}

extension ThermalReadingSource {
    public func reset() {}
}
