import Foundation
import Testing
@testable import GaugeCore

@Test func temperatureSummaryUsesHottestCPUAndGPU() {
    let readings = TemperatureSummary.readings(from: [
        ("Tp00", 35),
        ("Tp04", 34),
        ("Tg08", 32.6),
        ("Tg12", 32.2),
        ("Tm00", 33.0),
        ("Tm1M", 33.5),
        ("Tz11", 0),
        ("TTPD", -306_783_232),
        ("TB0T", 27.4),
    ])
    #expect(readings == [
        TemperatureReading(name: "CPU", celsius: 35),
        TemperatureReading(name: "Memory", celsius: 33.5),
        TemperatureReading(name: "GPU", celsius: 32.6),
    ])
}

private final class CountingKeySource: SMCKeySource, @unchecked Sendable {
    var scans = 0
    var reads: [[String]] = []
    let table: [SMCValue]

    init(_ table: [SMCValue]) {
        self.table = table
    }

    func sensors(prefix: String) throws -> [SMCValue] {
        scans += 1
        return table.filter { $0.key.hasPrefix(prefix) }
    }

    func values(keys: [String]) throws -> [String: SMCValue] {
        reads.append(keys)
        return Dictionary(uniqueKeysWithValues: table.filter { keys.contains($0.key) }.map { ($0.key, $0) })
    }
}

private func flt(_ key: String, _ value: Float) -> SMCValue {
    withUnsafeBytes(of: value.bitPattern.littleEndian) { SMCValue(key: key, type: "flt", bytes: Data($0)) }
}

@Test func temperatureReaderScansTheKeyTableOnce() throws {
    let source = CountingKeySource([
        flt("Tp00", 40),
        SMCValue(key: "Tpxx", type: "????", bytes: Data([1])),
        flt("TB0T", 27),
        flt("Tg08", 35),
    ])
    let reader = TemperatureReader(source: source, refresh: .zero)

    let first = try reader.read()
    let second = try reader.read()

    #expect(source.scans == 1)
    #expect(source.reads == [["Tp00", "Tg08"]])
    #expect(first == second)
    #expect(second.map(\.name) == ["CPU", "GPU"])
}

@Test func temperatureReaderRescansAfterReset() throws {
    let source = CountingKeySource([flt("Tp00", 40)])
    let reader = TemperatureReader(source: source)

    _ = try reader.read()
    reader.reset()
    _ = try reader.read()

    #expect(source.scans == 2)
}

private final class ManualClock: @unchecked Sendable {
    var now = ContinuousClock.now
}

@Test func temperatureReaderReusesReadingsUntilRefresh() throws {
    let source = CountingKeySource([flt("Tp00", 40)])
    let clock = ManualClock()
    let reader = TemperatureReader(source: source, refresh: .seconds(6), now: { clock.now })

    _ = try reader.read()
    clock.now += .seconds(5)
    _ = try reader.read()
    #expect(source.scans == 1)
    #expect(source.reads.isEmpty)

    clock.now += .seconds(1)
    _ = try reader.read()
    #expect(source.reads == [["Tp00"]])
}

@Test func temperatureSummaryOmitsAMissingGroup() {
    let readings = TemperatureSummary.readings(from: [("Tg08", 40)])
    #expect(readings == [TemperatureReading(name: "GPU", celsius: 40)])
}
