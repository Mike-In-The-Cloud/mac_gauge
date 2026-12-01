import Testing
@testable import GaugeCore

@Test func cpuReaderStubThrowsNotImplemented() {
    #expect(throws: ReaderError.notImplemented("CPUReader")) {
        try CPUReader().read()
    }
}
