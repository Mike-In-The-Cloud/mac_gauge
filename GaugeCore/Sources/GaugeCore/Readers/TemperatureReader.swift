import Foundation

public protocol TemperatureReadingSource: Sendable {
    func read() throws -> [TemperatureReading]
    func reset()
}

extension TemperatureReadingSource {
    public func reset() {}
}

/// SMC access for `TemperatureReader`, so tests can count key-table scans.
protocol SMCKeySource: Sendable {
    func sensors(prefix: String) throws -> [SMCValue]
    func values(keys: [String]) throws -> [String: SMCValue]
}

struct LiveSMCKeySource: SMCKeySource {
    func sensors(prefix: String) throws -> [SMCValue] {
        try SMCCatalog.sensors(prefix: prefix)
    }

    func values(keys: [String]) throws -> [String: SMCValue] {
        try SMCCatalog.values(keys: keys)
    }
}

/// Walks the SMC key table once, then reads only the CPU, GPU and memory keys that decoded to a number.
/// Each SMC read costs a kernel round trip, so readings are reused for `refresh`.
public final class TemperatureReader: TemperatureReadingSource, @unchecked Sendable {
    private let source: any SMCKeySource
    private let refresh: Duration
    private let now: @Sendable () -> ContinuousClock.Instant
    private let lock = NSLock()
    private var keys: [String]?
    private var last: (at: ContinuousClock.Instant, readings: [TemperatureReading])?

    public convenience init() {
        self.init(source: LiveSMCKeySource())
    }

    init(
        source: any SMCKeySource,
        refresh: Duration = .seconds(6),
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }
    ) {
        self.source = source
        self.refresh = refresh
        self.now = now
    }

    public func read() throws -> [TemperatureReading] {
        lock.lock()
        defer { lock.unlock() }
        let time = now()
        if let last, time - last.at < refresh {
            return last.readings
        }
        let samples: [(key: String, celsius: Double)]
        if let keys {
            let values = try source.values(keys: keys)
            samples = keys.compactMap { key in values[key].flatMap(Self.decode) }
        } else {
            samples = try source.sensors(prefix: "T").compactMap(Self.decode)
            keys = samples.map(\.key).filter { key in
                TemperatureSummary.groups.contains { key.hasPrefix($0.1) }
            }
        }
        let readings = TemperatureSummary.readings(from: samples)
        last = (time, readings)
        return readings
    }

    /// Rescans on the next read, in case the key set changed across sleep.
    public func reset() {
        lock.lock()
        defer { lock.unlock() }
        keys = nil
        last = nil
    }

    private static func decode(_ value: SMCValue) -> (key: String, celsius: Double)? {
        SMCDecode.value(type: value.type, bytes: Array(value.bytes)).map { (value.key, $0) }
    }
}
