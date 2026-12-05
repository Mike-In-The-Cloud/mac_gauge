import Foundation
import IOKit
import IOReportBridge

/// One IOReport channel delta. `group` is "Energy Model" or "CLPC".
public struct EnergyChannel: Sendable, Equatable {
    public var group: String
    public var name: String
    public var unit: String
    public var value: Int64

    public init(group: String = "Energy Model", name: String, unit: String, value: Int64) {
        self.group = group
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

/// Watts per rail for one sample interval.
public struct EnergyWatts: Sendable, Equatable {
    public var cpu: Double?
    public var gpu: Double?
    public var ane: Double?
    public var dram: Double?
    public var package: Double?
}

/// CPU, GPU, ANE, DRAM and package from AppleCLPC counters, falling back to the IOReport
/// "Energy Model" for CPU and GPU; system, adapter and battery from the SMC, with battery falling back
/// to `AppleSmartBattery`.
public final class PowerReader: PowerReadingSource, @unchecked Sendable {
    private static let channelCapacity: Int32 = 512

    private let lock = NSLock()
    private let handle: OpaquePointer?
    private let clock = ContinuousClock()
    private let origin: ContinuousClock.Instant
    private var cpuRate = EnergyRate()
    private var gpuRate = EnergyRate()
    private var lastSample: Double?

    public init() {
        handle = Self.open()
        origin = clock.now
    }

    deinit {
        IOReportBridgeClose(handle)
    }

    public func read() throws -> PowerSample {
        let energy = readEnergy()
        let smc = (try? SMCCatalog.values(keys: ["PSTR", "PDTR", "B0AP"])) ?? [:]
        let system = Self.smcWatts(smc["PSTR"])
        let adapter = Self.smcWatts(smc["PDTR"])
        let battery = Self.smcBatteryWatts(smc["B0AP"]) ?? Self.readBatteryWatts()
        if handle == nil && battery == nil && system == nil {
            throw ReaderError.notFound("IOReport, SMC power, and AppleSmartBattery")
        }
        return PowerSample(
            cpuWatts: energy.cpu,
            gpuWatts: energy.gpu,
            aneWatts: energy.ane,
            dramWatts: energy.dram,
            packageWatts: energy.package,
            systemWatts: system,
            adapterWatts: adapter,
            batteryWatts: battery
        )
    }

    public func reset() {
        lock.lock()
        defer { lock.unlock() }
        IOReportBridgeResetBaseline(handle)
        resetRates()
    }

    /// The AppleCLPC driver bundle and the reports Gauge subscribes to, or nil when unsupported.
    public static func clpcChannels() -> (bundle: String, driver: UInt64, channels: [CLPCKeys.Channel]?)? {
        var bundle = [CChar](repeating: 0, count: 128)
        var driver: UInt64 = 0
        guard IOReportBridgeCLPCDriver(&bundle, Int32(bundle.count), &driver) == IOReportBridgeOK else {
            return nil
        }
        let name = String(cString: bundle)
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        return (name, driver, CLPCKeys.channels(bundle: name, osMajor: major))
    }

    /// Group, name and unit of every subscribed channel.
    public static func channelNames() -> [String] {
        guard let handle = open() else { return [] }
        defer { IOReportBridgeClose(handle) }
        var buffer = [IOReportBridgeChannel](repeating: IOReportBridgeChannel(), count: Int(channelCapacity))
        var count: Int32 = 0
        guard IOReportBridgeListChannels(handle, &buffer, channelCapacity, &count) == IOReportBridgeOK else {
            return []
        }
        return buffer.prefix(Int(min(count, channelCapacity))).map { raw in
            let channel = Self.channel(from: raw)
            let unit = channel.unit.isEmpty ? "" : " [\(channel.unit)]"
            return "\(channel.group) / \(channel.name)\(unit)"
        }
    }

    private static func open() -> OpaquePointer? {
        var raw: [IOReportBridgeCLPCChannel] = []
        var driver: UInt64 = 0
        if let clpc = clpcChannels(), let channels = clpc.channels {
            driver = clpc.driver
            raw = channels.map { channel in
                var entry = IOReportBridgeCLPCChannel()
                entry.report_id = channel.reportID
                withUnsafeMutableBytes(of: &entry.name) { buffer in
                    for (offset, byte) in channel.rail.rawValue.utf8.prefix(buffer.count - 1).enumerated() {
                        buffer[offset] = byte
                    }
                }
                return entry
            }
        }
        return IOReportBridgeOpen(driver, raw, Int32(raw.count))
    }

    private func resetRates() {
        cpuRate.reset()
        gpuRate.reset()
        lastSample = nil
    }

    private func readEnergy() -> EnergyWatts {
        let none = EnergyWatts()
        guard let handle else { return none }
        lock.lock()
        defer { lock.unlock() }

        var buffer = [IOReportBridgeChannel](repeating: IOReportBridgeChannel(), count: Int(Self.channelCapacity))
        var count: Int32 = 0
        let status = IOReportBridgeSample(handle, &buffer, Self.channelCapacity, &count)
        let time = Self.seconds(clock.now - origin)
        guard status == IOReportBridgeOK else {
            if status == IOReportBridgeBaseline {
                lastSample = time
            } else {
                resetRates()
            }
            return none
        }

        let channels = buffer.prefix(Int(min(count, Self.channelCapacity))).map(Self.channel(from:))
        let elapsed = lastSample.map { time - $0 }
        lastSample = time
        let legacy = Self.energyBuckets(channels)
        let clpc = Self.clpcWatts(channels, seconds: elapsed)
        let legacyCPU = cpuRate.update(joules: legacy.cpu, at: time)
        let legacyGPU = gpuRate.update(joules: legacy.gpu, at: time)
        return EnergyWatts(
            cpu: clpc[.cpu] ?? legacyCPU,
            gpu: clpc[.gpu] ?? legacyGPU,
            ane: clpc[.ane],
            dram: clpc[.dram],
            package: clpc[.package]
        )
    }

    private static func channel(from raw: IOReportBridgeChannel) -> EnergyChannel {
        var raw = raw
        func text<T>(_ field: inout T) -> String {
            withUnsafeBytes(of: &field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        }
        return EnergyChannel(group: text(&raw.group), name: text(&raw.name), unit: text(&raw.unit), value: raw.value)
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
        let legacy = channels.filter { $0.group != "CLPC" }
        return (
            bucket(legacy, total: "CPU Energy", token: "CPU"),
            bucket(legacy, total: "GPU Energy", token: "GPU")
        )
    }

    /// Watts per rail from CLPC channel deltas over `seconds`. CLPC counters do not freeze, so a
    /// zero delta is a real idle reading. Values above 500 W are catch-up artefacts and dropped.
    public static func clpcWatts(_ channels: [EnergyChannel], seconds: Double?) -> [CLPCKeys.Rail: Double] {
        guard let seconds, seconds > 0 else { return [:] }
        var result: [CLPCKeys.Rail: Double] = [:]
        for channel in channels where channel.group == "CLPC" {
            guard let rail = CLPCKeys.Rail(rawValue: channel.name),
                  let joules = joules(channel.value, unit: channel.unit),
                  let watts = watts(joules: joules, seconds: seconds),
                  watts <= 500
            else { continue }
            result[rail] = watts
        }
        return result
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

    /// Watts from the SMC `B0AP` key, signed milliwatts that update every second. Positive while charging.
    public static func smcBatteryWatts(_ value: SMCValue?) -> Double? {
        guard let value, let milliwatts = SMCDecode.value(type: value.type, bytes: Array(value.bytes)),
              (-500_000...500_000).contains(milliwatts)
        else { return nil }
        return milliwatts / 1000
    }

    /// Watts from millivolts and signed milliamps. Positive while charging.
    public static func batteryWatts(millivolts: Int64, milliamps: Int64) -> Double {
        Double(millivolts) * Double(milliamps) / 1e6
    }
}
