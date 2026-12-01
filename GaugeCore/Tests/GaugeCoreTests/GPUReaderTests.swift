import Testing
@testable import GaugeCore

@Suite("GPUReaderTests")
struct GPUReaderTests {
    @Test func missingDeviceUtilizationKeyThrowsNotFound() {
        #expect(throws: ReaderError.notFound("Device Utilization %")) {
            try GPUStats.utilization(from: [:])
        }
    }

    @Test func publishedDeviceUtilizationBecomesFraction() throws {
        let fraction = try GPUStats.utilization(from: ["Device Utilization %": 4])
        #expect(fraction == 0.04)
    }

    @Test func maxUtilizationReturnsTheLargestFraction() throws {
        let lower = try GPUStats.utilization(from: ["Device Utilization %": 4])
        let higher = try GPUStats.utilization(from: ["Device Utilization %": 25])
        #expect(GPUStats.maxUtilization([lower, higher, lower]) == 0.25)
    }
}
