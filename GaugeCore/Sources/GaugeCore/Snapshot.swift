import Foundation

/// Immutable sample handed from the sampler to UI / probe. Optional fields stay nil when a reader fails.
public struct Snapshot: Sendable, Equatable {
    public var timestamp: Date
    public var cpuBusyFraction: Double?
    public var memoryUsedBytes: UInt64?
    public var memoryTotalBytes: UInt64?
    public var gpuBusyFraction: Double?
    public var fanRPM: [Double]?

    public init(
        timestamp: Date = .now,
        cpuBusyFraction: Double? = nil,
        memoryUsedBytes: UInt64? = nil,
        memoryTotalBytes: UInt64? = nil,
        gpuBusyFraction: Double? = nil,
        fanRPM: [Double]? = nil
    ) {
        self.timestamp = timestamp
        self.cpuBusyFraction = cpuBusyFraction
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = memoryTotalBytes
        self.gpuBusyFraction = gpuBusyFraction
        self.fanRPM = fanRPM
    }
}
