import Foundation

public struct PowerSample: Sendable, Equatable {
    public var cpuWatts: Double?
    public var gpuWatts: Double?
    public var aneWatts: Double?
    public var dramWatts: Double?
    /// The whole chip: CPU, GPU, ANE, memory and fabric.
    public var packageWatts: Double?
    /// The whole machine, from SMC `PSTR`.
    public var systemWatts: Double?
    /// Power in from the adapter, from SMC `PDTR`.
    public var adapterWatts: Double?
    /// Positive while charging, negative while draining.
    public var batteryWatts: Double?

    public init(
        cpuWatts: Double? = nil,
        gpuWatts: Double? = nil,
        aneWatts: Double? = nil,
        dramWatts: Double? = nil,
        packageWatts: Double? = nil,
        systemWatts: Double? = nil,
        adapterWatts: Double? = nil,
        batteryWatts: Double? = nil
    ) {
        self.cpuWatts = cpuWatts
        self.gpuWatts = gpuWatts
        self.aneWatts = aneWatts
        self.dramWatts = dramWatts
        self.packageWatts = packageWatts
        self.systemWatts = systemWatts
        self.adapterWatts = adapterWatts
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
