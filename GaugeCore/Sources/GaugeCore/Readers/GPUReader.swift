import Foundation

/// IOAccelerator `Device Utilization %`. Stub until probe confirms the key on this Mac.
public final class GPUReader: Reader, @unchecked Sendable {
    public typealias Value = Double

    public init() {}

    public func read() throws -> Double {
        throw ReaderError.notImplemented("GPUReader")
    }
}
