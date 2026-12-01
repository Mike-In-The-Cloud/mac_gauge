import Foundation
import SMCBridge

/// AppleSMC fan RPM via `SMCReading`. `init()` reads through `SMCBridgeReadKey`.
public final class FanReader: Reader, @unchecked Sendable {
    public typealias Value = [FanReading]

    private let smc: any SMCReading

    public init(_ smc: any SMCReading) {
        self.smc = smc
    }

    public convenience init() {
        self.init(SMCBridgeReading())
    }

    public func read() throws -> [FanReading] {
        let countValue = try smc.readKey("FNum")
        guard let count = fanCount(from: countValue) else {
            throw ReaderError.notFound("FNum")
        }

        var readings: [FanReading] = []
        for index in 0..<count {
            let actualValue = try smc.readKey(fanKey(index, "Ac"))
            guard let actualRPM = decodedNumber(actualValue) else {
                continue
            }
            readings.append(FanReading(
                index: index,
                actualRPM: actualRPM,
                minimumRPM: try optionalNumber(fanKey(index, "Mn")),
                maximumRPM: try optionalNumber(fanKey(index, "Mx")),
                targetRPM: try optionalNumber(fanKey(index, "Tg"))
            ))
        }
        return readings
    }

    private func fanKey(_ index: Int, _ suffix: String) -> String {
        "F\(index)\(suffix)"
    }

    private func fanCount(from value: SMCValue) -> Int? {
        guard let raw = decodedNumber(value) else { return nil }
        return Int(exactly: raw)
    }

    private func optionalNumber(_ key: String) throws -> Double? {
        let value: SMCValue
        do {
            value = try smc.readKey(key)
        } catch ReaderError.notFound {
            return nil
        }
        return decodedNumber(value)
    }

    /// `ui8`, little-endian `flt`, and big-endian `fpe2` (`UInt16 / 256`). Unknown types return nil.
    private func decodedNumber(_ value: SMCValue) -> Double? {
        switch normalizedType(value.type) {
        case "ui8":
            guard let byte = value.bytes.first else { return nil }
            return Double(byte)
        case "flt":
            guard value.bytes.count >= 4 else { return nil }
            let bytes = value.bytes.prefix(4)
            let bits = bytes.enumerated().reduce(UInt32(0)) { partial, item in
                partial | (UInt32(item.element) << (item.offset * 8))
            }
            return Double(Float(bitPattern: bits))
        case "fpe2":
            guard value.bytes.count >= 2 else { return nil }
            let raw = (UInt16(value.bytes[0]) << 8) | UInt16(value.bytes[1])
            return Double(raw) / 256
        default:
            return nil
        }
    }

    private func normalizedType(_ type: String) -> String {
        type.replacingOccurrences(of: "\0", with: "").trimmingCharacters(in: .whitespaces)
    }
}

private struct SMCBridgeReading: SMCReading {
    func readKey(_ key: String) throws -> SMCValue {
        let keyChars = key.utf8.map { CChar(bitPattern: $0) }
        guard keyChars.count == 4 else {
            throw ReaderError.notFound(key)
        }

        var connection = SMCBridgeConnection(connect: 0)
        let opened = SMCBridgeOpen(&connection)
        defer { _ = SMCBridgeClose(&connection) }
        guard opened == 0 else {
            throw ReaderError.mach(opened)
        }

        var typeBytes: [CChar] = [0, 0, 0, 0, 0]
        var dataBytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 32
        let status: Int32 = keyChars.withUnsafeBufferPointer { keyBuffer in
            typeBytes.withUnsafeMutableBufferPointer { typeBuffer in
                dataBytes.withUnsafeMutableBufferPointer { dataBuffer in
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
        guard status == 0, size > 0 else {
            throw ReaderError.notFound(key)
        }

        typeBytes[4] = 0
        let count = min(Int(size), dataBytes.count)
        let type = String(cString: typeBytes).trimmingCharacters(in: .whitespaces)
        return SMCValue(type: type, bytes: Data(dataBytes.prefix(count)))
    }
}
