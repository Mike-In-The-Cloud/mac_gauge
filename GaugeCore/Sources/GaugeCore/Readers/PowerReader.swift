import Foundation
import IOKit
import IOReportBridge

/// One IOReport "Energy Model" channel delta.
public struct EnergyChannel: Sendable, Equatable {
    public var name: String
    public var unit: String
    public var value: Int64

    public init(name: String, unit: String, value: Int64) {
        self.name = name
        self.unit = unit
        self.value = value
    }
}

/// Watts from an energy counter that may stall and later catch up in one step.
///
/// On macOS 27 the PMGR "Energy Model" CPU counters stop advancing for processes without
/// Apple's private entitlement, then jump by minutes of energy at once. Energy is divided by the
/// time since the counter last advanced, and only when that is within `maxGap`; the first advance
/// after a reset only arms the rate because its window is unknown.
public struct EnergyRate: Sendable, Equatable {
    public var maxGap: Double
    private var lastAdvance: Double?
    private var watts: Double?

    public init(maxGap: Double = 10) {
        self.maxGap = maxGap
    }

    public mutating func reset() {
        lastAdvance = nil
        watts = nil
    }

    /// `joules` used since the previous sample, taken at `time` seconds on a monotonic clock.
    public mutating func update(joules: Double?, at time: Double) -> Double? {
        guard let joules, joules.isFinite, joules >= 0 else {
            reset()
            return nil
        }
        if joules > 0 {
            if let last = lastAdvance, time - last <= maxGap {
                watts = PowerReader.watts(joules: joules, seconds: time - last)
            } else {
                watts = nil
            }
            lastAdvance = time
        } else if let last = lastAdvance, time - last > maxGap {
            watts = nil
        }
        return watts
    }
}

/// CPU and GPU from IOReport energy counters, battery from `AppleSmartBattery`.
public final class PowerReader: PowerReadingSource, @unchecked Sendable {
    private static let channelCapacity: Int32 = 512

    private let lock = NSLock()
    private let handle: OpaquePointer?
    private let clock = ContinuousClock()
    private let origin: ContinuousClock.Instant
    private var cpuRate = EnergyRate()
    private var gpuRate = EnergyRate()

    public init() {
        handle = IOReportBridgeOpen()
        origin = clock.now
    }

    deinit {
        IOReportBridgeClose(handle)
    }

    public func read() throws -> PowerSample {
        let (cpu, gpu) = readEnergy()
        let battery = Self.readBatteryWatts()
        let smc = (try? SMCCatalog.values(keys: ["PSTR", "PDTR"])) ?? [:]
        let system = Self.smcWatts(smc["PSTR"])
        let adapter = Self.smcWatts(smc["PDTR"])
        if handle == nil && battery == nil && system == nil {
            throw ReaderError.notFound("IOReport, SMC power, and AppleSmartBattery")
        }
        return PowerSample(
            cpuWatts: cpu,
            gpuWatts: gpu,
            systemWatts: system,
            adapterWatts: adapter,
            batteryWatts: battery
        )
    }

    public func reset() {
        lock.lock()
        defer { lock.unlock() }
        IOReportBridgeResetBaseline(handle)
        cpuRate.reset()
        gpuRate.reset()
    }

    /// Names and units of the subscribed "Energy Model" channels.
    public static func channelNames() -> [String] {
        guard let handle = IOReportBridgeOpen() else { return [] }
        defer { IOReportBridgeClose(handle) }
        var buffer = [IOReportBridgeChannel](repeating: IOReportBridgeChannel(), count: Int(channelCapacity))
        var count: Int32 = 0
        guard IOReportBridgeListChannels(handle, &buffer, channelCapacity, &count) == IOReportBridgeOK else {
            return []
        }
        return buffer.prefix(Int(min(count, channelCapacity))).map { raw in
            let channel = Self.channel(from: raw)
            return channel.unit.isEmpty ? channel.name : "\(channel.name) [\(channel.unit)]"
        }
    }

    private func readEnergy() -> (cpu: Double?, gpu: Double?) {
        guard let handle else { return (nil, nil) }
        lock.lock()
        defer { lock.unlock() }

        var buffer = [IOReportBridgeChannel](repeating: IOReportBridgeChannel(), count: Int(Self.channelCapacity))
        var count: Int32 = 0
        let status = IOReportBridgeSample(handle, &buffer, Self.channelCapacity, &count)
        guard status == IOReportBridgeOK else {
            if status != IOReportBridgeBaseline {
                cpuRate.reset()
                gpuRate.reset()
            }
            return (nil, nil)
        }

        let time = Self.seconds(clock.now - origin)
        let channels = buffer.prefix(Int(min(count, Self.channelCapacity))).map(Self.channel(from:))
        let joules = Self.energyBuckets(channels)
        return (
            cpuRate.update(joules: joules.cpu, at: time),
            gpuRate.update(joules: joules.gpu, at: time)
        )
    }

    private static func channel(from raw: IOReportBridgeChannel) -> EnergyChannel {
        var raw = raw
        let name = withUnsafeBytes(of: &raw.name) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let unit = withUnsafeBytes(of: &raw.unit) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return EnergyChannel(name: name, unit: unit, value: raw.value)
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    private static func readBatteryWatts() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }

        func number(_ key: String) -> NSNumber? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? NSNumber
        }
        guard let voltage = number("Voltage"), let amperage = number("Amperage") else { return nil }
        return batteryWatts(millivolts: voltage.int64Value, milliamps: signedMilliamps(amperage.int64Value))
    }

    // MARK: Pure helpers

    /// Joules for a raw energy counter in `unit` (`mJ`, `uJ`, `nJ`, `J`), or nil for other units.
    public static func joules(_ value: Int64, unit: String) -> Double? {
        let perJoule: Double
        switch unit.trimmingCharacters(in: .whitespaces) {
        case "J": perJoule = 1
        case "mJ": perJoule = 1e3
        case "uJ", "\u{00B5}J", "\u{03BC}J": perJoule = 1e6
        case "nJ": perJoule = 1e9
        default: return nil
        }
        return Double(value) / perJoule
    }

    /// Average watts over `seconds`, or nil when no time has passed.
    public static func watts(joules: Double, seconds: Double) -> Double? {
        guard seconds > 0, joules.isFinite, joules >= 0 else { return nil }
        return joules / seconds
    }

    /// CPU and GPU joules. Uses the "CPU Energy" / "GPU Energy" totals when present; otherwise sums
    /// the channels that mention CPU or GPU, skipping sub-components that a total already includes.
    public static func energyBuckets(_ channels: [EnergyChannel]) -> (cpu: Double?, gpu: Double?) {
        (
            bucket(channels, total: "CPU Energy", token: "CPU"),
            bucket(channels, total: "GPU Energy", token: "GPU")
        )
    }

    private static func bucket(_ channels: [EnergyChannel], total: String, token: String) -> Double? {
        if let exact = channels.first(where: { $0.name == total || $0.name == token }) {
            return joules(exact.value, unit: exact.unit)
        }
        let parts = channels.filter { $0.name.contains(token) && !isSubComponent($0.name) }
        let values = parts.compactMap { joules($0.value, unit: $0.unit) }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    /// Per-core (`MCPU0_1`), SRAM, and DTL channels are already counted in their cluster channel.
    private static func isSubComponent(_ name: String) -> Bool {
        name.contains("_") || name.contains("SRAM") || name.contains("DTL")
    }

    /// `Amperage` is signed but can arrive as the unsigned 32-bit pattern of a negative value.
    /// A 64-bit pattern already reads back negative through `int64Value`.
    public static func signedMilliamps(_ raw: Int64) -> Int64 {
        if raw > Int64(Int32.max), raw <= Int64(UInt32.max) {
            return Int64(Int32(truncatingIfNeeded: raw))
        }
        return raw
    }

    /// Watts from an SMC power key, or nil when it is missing, undecodable, or outside 0...500 W.
    public static func smcWatts(_ value: SMCValue?) -> Double? {
        guard let value, let watts = SMCDecode.value(type: value.type, bytes: Array(value.bytes)),
              watts.isFinite, (0...500).contains(watts)
        else { return nil }
        return watts
    }

    /// Watts from millivolts and signed milliamps. Positive while charging.
    public static func batteryWatts(millivolts: Int64, milliamps: Int64) -> Double {
        Double(millivolts) * Double(milliamps) / 1e6
    }
}
