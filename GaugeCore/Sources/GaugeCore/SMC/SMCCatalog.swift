import Foundation
import SMCBridge

/// Reads the SMC, one connection per call.
enum SMCCatalog {
    private static let shared = SharedConnection()

    /// Returns every key with the given prefix. Walks the whole key table, so callers should cache the result.
    static func sensors(prefix: String) throws -> [SMCValue] {
        try shared.with { connection, info in
            var count: UInt32 = 0
            guard SMCBridgeKeyCount(&connection, &count) == 0 else {
                throw ReaderError.notFound("SMC keys")
            }

            var sensors: [SMCValue] = []
            for index in 0..<count {
                var keyBuf = [CChar](repeating: 0, count: 5)
                guard SMCBridgeKeyAtIndex(&connection, index, &keyBuf) == 0 else { continue }
                let name = String(cString: keyBuf)
                guard name.hasPrefix(prefix), name.utf8.count == 4 else { continue }
                if let value = read(name, &connection, &info) {
                    sensors.append(value)
                }
            }
            return sensors
        }
    }

    /// Reads the named keys. Missing keys are left out.
    static func values(keys: [String]) throws -> [String: SMCValue] {
        try shared.with { connection, info in
            var values: [String: SMCValue] = [:]
            for name in keys where name.utf8.count == 4 {
                values[name] = read(name, &connection, &info)
            }
            return values
        }
    }

    static func value(key: String) throws -> SMCValue? {
        try values(keys: [key])[key]
    }

    /// Type and size per key, so repeat reads skip the key-info call.
    struct KeyInfo {
        var type: String
        var size: UInt32
    }

    private static func read(
        _ name: String,
        _ connection: inout SMCBridgeConnection,
        _ info: inout [String: KeyInfo]
    ) -> SMCValue? {
        var key = [CChar](repeating: 0, count: 4)
        for (offset, byte) in name.utf8.enumerated() {
            key[offset] = CChar(bitPattern: byte)
        }
        var bytes = [UInt8](repeating: 0, count: 32)

        if let known = info[name] {
            let status = key.withUnsafeBufferPointer { keyBuffer in
                bytes.withUnsafeMutableBufferPointer { dataBuffer in
                    SMCBridgeReadKnownKey(&connection, keyBuffer.baseAddress, known.size, dataBuffer.baseAddress)
                }
            }
            guard status == 0 else { return nil }
            return SMCValue(key: name, type: known.type, bytes: Data(bytes.prefix(Int(known.size))))
        }

        var typeBuf = [CChar](repeating: 0, count: 5)
        var size: UInt32 = 32
        let status = key.withUnsafeBufferPointer { keyBuffer in
            typeBuf.withUnsafeMutableBufferPointer { typeBuffer in
                bytes.withUnsafeMutableBufferPointer { dataBuffer in
                    SMCBridgeReadKey(
                        &connection,
                        keyBuffer.baseAddress,
                        typeBuffer.baseAddress,
                        dataBuffer.baseAddress,
                        &size
                    )
                }
            }
        }
        guard status == 0, size > 0 else { return nil }
        typeBuf[4] = 0
        let type = String(cString: typeBuf).trimmingCharacters(in: .whitespaces)
        let length = min(size, 32)
        info[name] = KeyInfo(type: type, size: length)
        return SMCValue(key: name, type: type, bytes: Data(bytes.prefix(Int(length))))
    }
}

/// Opens the SMC for one batch of reads and closes it straight after, so no connection is held
/// across display or system sleep. Key info survives between batches.
private final class SharedConnection: @unchecked Sendable {
    private let lock = NSLock()
    private var info: [String: SMCCatalog.KeyInfo] = [:]

    func with<T>(_ body: (inout SMCBridgeConnection, inout [String: SMCCatalog.KeyInfo]) throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }
        var connection = SMCBridgeConnection(connect: 0)
        let opened = SMCBridgeOpen(&connection)
        guard opened == 0 else { throw ReaderError.mach(opened) }
        defer { _ = SMCBridgeClose(&connection) }
        return try body(&connection, &info)
    }
}
