import Foundation

/// One OS metric source. Implementations keep their own state (prior CPU ticks, SMC connection, etc.).
public protocol Reader<Value>: Sendable {
    associatedtype Value: Sendable
    func read() throws -> Value
    func reset()
}

public extension Reader {
    func reset() {}
}

public enum ReaderError: Error, Sendable, Equatable {
    case notImplemented(String)
    case notFound(String)
    case mach(Int32)
}
