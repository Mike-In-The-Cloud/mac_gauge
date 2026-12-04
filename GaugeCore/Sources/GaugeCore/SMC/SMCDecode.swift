@_exported import SMCBridge

/// Decodes AppleSMC data by the 4-character type code.
public enum SMCDecode {
    /// `ui8` is one byte. `flt` is a little-endian IEEE-754 single. `si32` is a little-endian `Int32`.
    /// `fpe2` is a big-endian `UInt16 / 256`.
    /// Trailing spaces are ignored because SMC type codes are four characters.
    public static func value(type: String, bytes: [UInt8]) -> Double? {
        switch type.trimmingCharacters(in: .whitespaces) {
        case "ui8":
            guard let byte = bytes.first else { return nil }
            return Double(byte)
        case "flt":
            guard bytes.count >= 4 else { return nil }
            let bits = UInt32(bytes[0])
                | (UInt32(bytes[1]) << 8)
                | (UInt32(bytes[2]) << 16)
                | (UInt32(bytes[3]) << 24)
            return Double(Float(bitPattern: bits))
        case "si32":
            guard bytes.count >= 4 else { return nil }
            let bits = UInt32(bytes[0])
                | (UInt32(bytes[1]) << 8)
                | (UInt32(bytes[2]) << 16)
                | (UInt32(bytes[3]) << 24)
            return Double(Int32(bitPattern: bits))
        case "fpe2":
            guard bytes.count >= 2 else { return nil }
            let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            return Double(raw) / 256.0
        default:
            return nil
        }
    }
}
