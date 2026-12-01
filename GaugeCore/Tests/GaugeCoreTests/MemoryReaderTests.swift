import Testing
@testable import GaugeCore

@Test func memoryReaderStubThrowsNotImplemented() {
    #expect(throws: ReaderError.notImplemented("MemoryReader")) {
        try MemoryReader().read()
    }
}
