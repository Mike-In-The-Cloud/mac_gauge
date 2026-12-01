import XCTest
@testable import GaugeCore

final class SamplerTests: XCTestCase {
    func testSampleOnceReturnsEmptySnapshot() async {
        let snapshot = await Sampler().sampleOnce()
        XCTAssertNil(snapshot.cpuBusyFraction)
        XCTAssertNil(snapshot.memoryUsedBytes)
        XCTAssertNil(snapshot.gpuBusyFraction)
        XCTAssertNil(snapshot.fanRPM)
    }
}
