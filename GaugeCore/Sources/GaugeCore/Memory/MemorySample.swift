public enum MemoryPressure: String, Sendable, Equatable {
    case normal, warning, critical
}

public struct MemorySample: Sendable, Equatable {
    public var usedBytes: UInt64
    public var totalBytes: UInt64
    public var pressure: MemoryPressure
    public var swapUsedBytes: UInt64
    public var compressedBytes: UInt64

    public init(
        usedBytes: UInt64,
        totalBytes: UInt64,
        pressure: MemoryPressure = .normal,
        swapUsedBytes: UInt64 = 0,
        compressedBytes: UInt64 = 0
    ) {
        self.usedBytes = usedBytes
        self.totalBytes = totalBytes
        self.pressure = pressure
        self.swapUsedBytes = swapUsedBytes
        self.compressedBytes = compressedBytes
    }
}
