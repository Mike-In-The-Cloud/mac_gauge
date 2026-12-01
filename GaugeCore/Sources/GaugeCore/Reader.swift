import Foundation

/// One OS metric source. Implementations keep their own state (prior CPU ticks, SMC connection, etc.).
public protocol Reader<Value>: Sendable {
    associatedtype Value: Sendable
    func read() throws -> Value
}

public enum ReaderError: Error, Sendable, Equatable {
    case notImplemented(String)
    case notFound(String)
    case mach(Int32)
}
