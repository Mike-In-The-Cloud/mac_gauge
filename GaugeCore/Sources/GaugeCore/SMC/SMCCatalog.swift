import Foundation
import SMCBridge

enum SMCCatalog {
    /// Opens the SMC once and returns every key with the given prefix.
    static func sensors(prefix: String) throws -> [SMCValue] {
        var connection = SMCBridgeConnection(connect: 0)
        let opened = SMCBridgeOpen(&connection)
        guard opened == 0 else { throw ReaderError.mach(opened) }
        defer { _ = SMCBridgeClose(&connection) }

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

            var key = [CChar](repeating: 0, count: 4)
            for (offset, byte) in name.utf8.enumerated() {
                key[offset] = CChar(bitPattern: byte)
            }
            var typeBuf = [CChar](repeating: 0, count: 5)
            var bytes = [UInt8](repeating: 0, count: 32)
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
            guard status == 0, size > 0 else { continue }
            typeBuf[4] = 0
            let type = String(cString: typeBuf).trimmingCharacters(in: .whitespaces)
            let payload = Data(bytes.prefix(Int(size)))
            sensors.append(SMCValue(key: name, type: type, bytes: payload))
        }
        return sensors
    }
}
