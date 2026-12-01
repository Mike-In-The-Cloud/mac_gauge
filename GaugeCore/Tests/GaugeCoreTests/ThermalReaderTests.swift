import Foundation
import Testing
@testable import GaugeCore

@Test func thermalStateMapsToLevel() {
    #expect(ThermalReader.level(.nominal) == .nominal)
    #expect(ThermalReader.level(.fair) == .fair)
    #expect(ThermalReader.level(.serious) == .serious)
    #expect(ThermalReader.level(.critical) == .critical)
}

@Test func samplerReportsThermalLevel() async {
    let sampler = Sampler(
        cpu: ThermalFakeCPU(),
        memory: ThermalFakeMemory(),
        gpu: ThermalFakeGPU(),
        fan: ThermalFakeFan(),
        thermal: ThermalFakeSource(level: .serious),
        interval: .seconds(2)
    )

    let snapshot = await sampler.sampleOnce()

    #expect(snapshot.thermal == .serious)
}

private struct ThermalFakeSource: ThermalReadingSource {
    let level: ThermalLevel
    func read() throws -> ThermalLevel { level }
}

private final class ThermalFakeCPU: CPUReading, @unchecked Sendable {
    func read() throws -> CPUSample { CPUSample(busyFraction: nil) }
    func reset() {}
}

private final class ThermalFakeMemory: MemoryReading, @unchecked Sendable {
    func read() throws -> MemorySample { MemorySample(usedBytes: 0, totalBytes: 1) }
    func reset() {}
}

private final class ThermalFakeGPU: GPUReading, @unchecked Sendable {
    func read() throws -> Double { 0 }
    func reset() {}
}

private final class ThermalFakeFan: FanReadingSource, @unchecked Sendable {
    func read() throws -> [FanReading] { [] }
    func reset() {}
}
