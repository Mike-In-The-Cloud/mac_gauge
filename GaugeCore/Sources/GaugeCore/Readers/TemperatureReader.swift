import Foundation

public protocol TemperatureReadingSource: Sendable {
    func read() throws -> [TemperatureReading]
    func reset()
}

extension TemperatureReadingSource {
    public func reset() {}
}

public final class TemperatureReader: TemperatureReadingSource, @unchecked Sendable {
    public init() {}

    public func read() throws -> [TemperatureReading] {
        let sensors = try SMCCatalog.sensors(prefix: "T")
        let samples = sensors.compactMap { sensor -> (key: String, celsius: Double)? in
            guard let celsius = SMCDecode.value(type: sensor.type, bytes: Array(sensor.bytes)) else {
                return nil
            }
            return (sensor.key, celsius)
        }
        return TemperatureSummary.readings(from: samples)
    }
}
