import Foundation

/// Whole-machine CPU busy fraction via `host_processor_info`. Stub until milestone 1.
public final class CPUReader: Reader, @unchecked Sendable {
    public typealias Value = CPUSample

    public init() {}

    public func read() throws -> CPUSample {
        throw ReaderError.notImplemented("CPUReader")
    }
}
