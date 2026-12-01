import Foundation

public struct MemorySample: Sendable, Equatable {
    public var usedBytes: UInt64
    public var totalBytes: UInt64

    public init(usedBytes: UInt64, totalBytes: UInt64) {
        self.usedBytes = usedBytes
        self.totalBytes = totalBytes
    }
}

/// App + wired + compressed via `host_statistics64`. Stub until milestone 1.
public final class MemoryReader: Reader, @unchecked Sendable {
    public typealias Value = MemorySample

    public init() {}

    public func read() throws -> MemorySample {
        throw ReaderError.notImplemented("MemoryReader")
    }
}
