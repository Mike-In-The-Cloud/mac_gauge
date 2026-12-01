import Foundation

/// App + wired + compressed via `host_statistics64`. Stub until milestone 1.
public final class MemoryReader: Reader, @unchecked Sendable {
    public typealias Value = MemorySample

    public init() {}

    public func read() throws -> MemorySample {
        throw ReaderError.notImplemented("MemoryReader")
    }
}
