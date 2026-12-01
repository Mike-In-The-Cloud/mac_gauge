import Foundation
import SMCBridge

/// AppleSMC fan RPM via `SMCBridge`. Stub until C bridge is implemented.
public final class FanReader: Reader, @unchecked Sendable {
    public typealias Value = [Double]

    public init() {}

    public func read() throws -> [Double] {
        var connection = SMCBridgeConnection(connect: 0)
        let opened = SMCBridgeOpen(&connection)
        defer { _ = SMCBridgeClose(&connection) }
        guard opened == 0 else {
            throw ReaderError.notImplemented("FanReader / SMCBridge")
        }
        return []
    }
}
