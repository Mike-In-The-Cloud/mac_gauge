/// AppleCLPC energy report IDs for macOS 27.
///
/// The IOReport "Energy Model" counters only update for Apple-entitled processes on macOS 27.
/// AppleCLPC keeps equivalent counters that are not gated, but they cannot be enumerated, so
/// each driver's report keys are listed here. Keys and indices are from macmon `src/clpc.rs`
/// (https://github.com/vladkens/macmon, MIT License, Copyright (c) vladkens), generated from
/// macOS 27.2. Re-check them against that file after macOS updates.
public enum CLPCKeys {
    public enum Rail: String, CaseIterable, Sendable {
        case cpu = "CPU"
        case gpu = "GPU"
        case ane = "ANE"
        case dram = "DRAM"
        case package = "Package"

        var index27: UInt32 {
            switch self {
            case .cpu: 16
            case .gpu: 25
            case .ane: 24
            case .dram: 26
            case .package: 9
            }
        }
    }

    /// One report to subscribe to, in nJ.
    public struct Channel: Equatable, Sendable {
        public var rail: Rail
        public var reportID: UInt64
    }

    /// `(cpu, gpu, ane, dram, package)` low identifiers by driver bundle.
    private static let keys: [String: (UInt32, UInt32, UInt32, UInt32, UInt32)] = [
        "com.apple.driver.AppleT6000CLPCv3": (0x4747_9059, 0x4519_BF1E, 0x9AAA_17F8, 0xD6CA_0CFB, 0x3C7A_F4B5),
        "com.apple.driver.AppleT6002CLPC": (0xB501_816B, 0x9E2C_3E8B, 0x14D5_A574, 0x7670_4B08, 0xE16C_1380),
        "com.apple.driver.AppleT6020CLPC": (0xE301_CD75, 0x8F34_CC7A, 0x7415_FB0F, 0x2624_4BB6, 0x9877_104C),
        "com.apple.driver.AppleT6022CLPC": (0x76F5_FD21, 0x9062_4499, 0x3C09_7307, 0xE8F2_DDF9, 0xEF56_DDF3),
        "com.apple.driver.AppleT6030CLPC": (0xBE03_A01A, 0x472D_6C9C, 0xB899_0C38, 0x2380_9C0F, 0xD9AC_8450),
        "com.apple.driver.AppleT6031CLPC": (0xD81E_0084, 0x1085_F98B, 0x313A_3BE1, 0x65FF_699D, 0xFC3F_CE99),
        "com.apple.driver.AppleT6032CLPC": (0xF4A2_1308, 0x85E8_0513, 0x63DC_8E25, 0x63DC_AAE5, 0xFAA8_ECC3),
        "com.apple.driver.AppleT6041CLPC": (0x263C_F1F0, 0x22E4_CF59, 0x7849_FB5C, 0xFE93_2624, 0xF708_48A3),
        "com.apple.driver.AppleT6050CLPC": (0xD3AB_60BB, 0x27CD_4CE5, 0x8C0F_1C59, 0xF3C8_1737, 0x958C_FDA5),
        "com.apple.driver.AppleT6050dCLPC": (0x18B3_010E, 0xEDEC_A11A, 0x188B_D883, 0xA331_96F9, 0x9EE7_9A95),
        "com.apple.driver.AppleT8103CLPCv3": (0x2CDD_31F2, 0x21BE_CF42, 0x0667_FB81, 0xC0C2_0839, 0xD685_8D06),
        "com.apple.driver.AppleT8112CLPC": (0xB543_5137, 0x638D_9D52, 0xEA08_9C36, 0x8B6E_0FAA, 0x824B_CAD4),
        "com.apple.driver.AppleT8122CLPC": (0x54B5_1C99, 0xCE2D_D9DC, 0x960A_FE2F, 0x0B96_41D3, 0x9709_CB31),
        "com.apple.driver.AppleT8132CLPC": (0x4A85_4D94, 0x3B3E_3B79, 0x1FF4_A9EC, 0x9A44_D225, 0x6AB9_90D0),
        "com.apple.driver.AppleT8140CLPC": (0x9BF5_4436, 0xEF70_589C, 0x569D_941B, 0x035F_5005, 0x7F14_616C),
        "com.apple.driver.AppleT8142CLPC": (0x4370_8744, 0x6A01_0933, 0xBC5E_FDF0, 0xE136_33AA, 0xA65A_B9A8),
        "com.apple.driver.AppleT8152CLPC": (0x485D_4BFC, 0x1178_4654, 0x9380_C6BB, 0xE17C_13BF, 0xF6ED_063B),
    ]

    public static func reportID(index: UInt32, key: UInt32) -> UInt64 {
        (UInt64(index) << 32) | UInt64(key)
    }

    /// Reports for `bundle` on macOS `osMajor`, or nil when the driver or release is unknown.
    public static func channels(bundle: String, osMajor: Int) -> [Channel]? {
        guard osMajor == 27, let key = keys[bundle] else { return nil }
        let lows: [Rail: UInt32] = [.cpu: key.0, .gpu: key.1, .ane: key.2, .dram: key.3, .package: key.4]
        return Rail.allCases.map { rail in
            Channel(rail: rail, reportID: reportID(index: rail.index27, key: lows[rail]!))
        }
    }
}
