import Testing
@testable import GaugeCore

@Test func sampleOnceReturnsEmptySnapshot() async {
    let snapshot = await Sampler().sampleOnce()
    #expect(snapshot.cpu == nil)
    #expect(snapshot.memory == nil)
    #expect(snapshot.gpuBusyFraction == nil)
    #expect(snapshot.fans == nil)
}
