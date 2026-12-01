import Foundation

public struct TemperatureReading: Sendable, Equatable {
    public var name: String
    public var celsius: Double

    public init(name: String, celsius: Double) {
        self.name = name
        self.celsius = celsius
    }
}

enum TemperatureSummary {
    /// Hottest `Tp*` sensor is the CPU, `Tm*` the memory, and `Tg*` the GPU.
    static let groups = [("CPU", "Tp"), ("Memory", "Tm"), ("GPU", "Tg")]

    static func readings(from samples: [(key: String, celsius: Double)]) -> [TemperatureReading] {
        groups.compactMap { name, prefix in
            let values = samples.compactMap { sample -> Double? in
                guard sample.key.hasPrefix(prefix), (1...125).contains(sample.celsius) else { return nil }
                return sample.celsius
            }
            guard let hottest = values.max() else { return nil }
            return TemperatureReading(name: name, celsius: hottest)
        }
    }
}
