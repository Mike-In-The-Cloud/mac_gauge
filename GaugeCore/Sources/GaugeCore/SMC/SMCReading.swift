import Foundation

public struct SMCValue: Sendable, Equatable {
    public var type: String
    public var bytes: Data

    public init(type: String, bytes: Data) {
        self.type = type
        self.bytes = bytes
    }
}

public protocol SMCReading: Sendable {
    func readKey(_ key: String) throws -> SMCValue
}
