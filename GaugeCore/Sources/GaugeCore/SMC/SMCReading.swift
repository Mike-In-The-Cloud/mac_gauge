import Foundation

public struct SMCValue: Sendable, Equatable {
    public var key: String
    public var type: String
    public var bytes: Data

    public init(key: String = "", type: String, bytes: Data) {
        self.key = key
        self.type = type
        self.bytes = bytes
    }
}

public protocol SMCReading: Sendable {
    func readKey(_ key: String) throws -> SMCValue
}
