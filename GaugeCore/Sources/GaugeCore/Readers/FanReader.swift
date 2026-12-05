import Foundation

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

    /// An empty list means the Mac has no fans: `FNum` is 0 or missing.
    public func read() throws -> [FanReading] {
        let countValue: SMCValue
        do {
            countValue = try smc.readKey("FNum")
        } catch ReaderError.notFound {
            return []
        }
        guard let count = fanCount(from: countValue) else {
            throw ReaderError.notFound("FNum")
        }

        let suffixes = ["Ac", "Mn", "Mx", "Tg"]
        let values = try smc.readKeys((0..<count).flatMap { index in suffixes.map { fanKey(index, $0) } })
        func number(_ index: Int, _ suffix: String) -> Double? {
            values[fanKey(index, suffix)].flatMap(decodedNumber)
        }

        var readings: [FanReading] = []
        for index in 0..<count {
            guard values[fanKey(index, "Ac")] != nil else {
                throw ReaderError.notFound(fanKey(index, "Ac"))
            }
            guard let actualRPM = number(index, "Ac") else {
                continue
            }
            readings.append(FanReading(
                index: index,
                actualRPM: actualRPM,
                minimumRPM: number(index, "Mn"),
                maximumRPM: number(index, "Mx"),
                targetRPM: number(index, "Tg")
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

/// Reads all fan keys over one SMC connection per call.
private struct SMCBridgeReading: SMCReading {
    func readKey(_ key: String) throws -> SMCValue {
        guard let value = try SMCCatalog.value(key: key) else {
            throw ReaderError.notFound(key)
        }
        return value
    }

    func readKeys(_ keys: [String]) throws -> [String: SMCValue] {
        try SMCCatalog.values(keys: keys)
    }
}
