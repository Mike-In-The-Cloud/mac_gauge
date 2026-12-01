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
    /// Reads several keys at once. Missing keys are left out; other errors are thrown.
    func readKeys(_ keys: [String]) throws -> [String: SMCValue]
}

extension SMCReading {
    public func readKeys(_ keys: [String]) throws -> [String: SMCValue] {
        var values: [String: SMCValue] = [:]
        for key in keys {
            do {
                values[key] = try readKey(key)
            } catch ReaderError.notFound {
                continue
            }
        }
        return values
    }
}
