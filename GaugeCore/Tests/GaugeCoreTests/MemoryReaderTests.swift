import Foundation
import Testing
@testable import GaugeCore

@Test func usedBytesSumsAppWiredAndCompressedPages() {
    let counts = MemoryPageCounts(
        internalPages: 100,
        purgeablePages: 40,
        wiredPages: 7,
        compressedPages: 3
    )
    #expect(MemoryMath.usedBytes(counts, pageSize: 4_096) == 286_720)
}

@Test func usedBytesTreatsInternalBelowPurgeableAsZeroAppPages() {
    let counts = MemoryPageCounts(
        internalPages: 4,
        purgeablePages: 9,
        wiredPages: 7,
        compressedPages: 3
    )
    #expect(MemoryMath.usedBytes(counts, pageSize: 4_096) == 40_960)
}

@Test func usedBytesScalesWithPageSize() {
    let counts = MemoryPageCounts(
        internalPages: 10,
        purgeablePages: 1,
        wiredPages: 2,
        compressedPages: 3
    )
    #expect(MemoryMath.usedBytes(counts, pageSize: 1) == 14)
    #expect(MemoryMath.usedBytes(counts, pageSize: 16_384) == 229_376)
}

@Test func compressedBytesScalesCompressedPagesOnly() {
    let counts = MemoryPageCounts(
        internalPages: 100,
        purgeablePages: 40,
        wiredPages: 7,
        compressedPages: 3
    )
    #expect(MemoryMath.compressedBytes(counts, pageSize: 16_384) == 49_152)
}

@Test func memoryReaderReportsCompressedWithinUsed() throws {
    let sample = try MemoryReader().read()
    #expect(sample.compressedBytes <= sample.usedBytes)
}

@Test func memoryReaderReportsPhysicalTotal() throws {
    let sample = try MemoryReader().read()
    #expect(sample.totalBytes == ProcessInfo.processInfo.physicalMemory)
    #expect(sample.usedBytes > 0)
    #expect(sample.pressure == .normal || sample.pressure == .warning || sample.pressure == .critical)
}
