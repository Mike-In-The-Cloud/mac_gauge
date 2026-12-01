import Foundation

public struct Snapshot: Sendable, Equatable {
    public var timestamp: Date
    public var cpu: CPUSample?
    public var memory: MemorySample?
    public var gpuBusyFraction: Double?
    public var fans: [FanReading]?
    public var temperatures: [TemperatureReading]?
    public var power: PowerSample?
    public var thermal: ThermalLevel?

    public init(
        timestamp: Date = .now,
        cpu: CPUSample? = nil,
        memory: MemorySample? = nil,
        gpuBusyFraction: Double? = nil,
        fans: [FanReading]? = nil,
        temperatures: [TemperatureReading]? = nil,
        power: PowerSample? = nil,
        thermal: ThermalLevel? = nil
    ) {
        self.power = power
        self.thermal = thermal
        self.timestamp = timestamp
        self.cpu = cpu
        self.memory = memory
        self.gpuBusyFraction = gpuBusyFraction
        self.fans = fans
        self.temperatures = temperatures
    }
}
