import Foundation
import Testing
@testable import GaugeCore

@Suite struct FanReaderTests {
    @Test func readsTwoFansFromFakeSMC() throws {
        let smc = DictionarySMC(values: [
            "FNum": ui8(2),
            "F0Ac": flt(0),
            "F0Mn": SMCValue(type: "unkn", bytes: Data([0x11, 0x22, 0x33, 0x44])),
            "F1Ac": flt(2400),
        ])

        let readings = try FanReader(smc).read()

        #expect(readings == [
            FanReading(index: 0, actualRPM: 0, minimumRPM: nil),
            FanReading(index: 1, actualRPM: 2400, targetRPM: nil),
        ])
    }

    @Test func missingFanCountMeansNoFans() throws {
        #expect(try FanReader(DictionarySMC(values: [:])).read() == [])
    }

    @Test func zeroFanCountMeansNoFans() throws {
        #expect(try FanReader(DictionarySMC(values: ["FNum": ui8(0)])).read() == [])
    }

    @Test func unknownFanCountTypeReturnsNoFans() {
        let smc = DictionarySMC(values: [
            "FNum": SMCValue(type: "unkn", bytes: Data([2])),
            "F0Ac": flt(2400),
        ])
        #expect(throws: ReaderError.notFound("FNum")) {
            try FanReader(smc).read()
        }
    }

    @Test func unknownActualTypeOmitsThatFan() throws {
        let smc = DictionarySMC(values: [
            "FNum": ui8(2),
            "F0Ac": SMCValue(type: "unkn", bytes: Data([0, 0, 0, 0])),
            "F1Ac": flt(2400),
            "F1Tg": flt(1800),
        ])
        #expect(try FanReader(smc).read() == [
            FanReading(index: 1, actualRPM: 2400, targetRPM: 1800),
        ])
    }

    @Test func presentMinimumMaximumAndTargetAreDecoded() throws {
        let smc = DictionarySMC(values: [
            "FNum": ui8(1),
            "F0Ac": flt(1000),
            "F0Mn": flt(500),
            "F0Mx": fpe2(0x0100),
            "F0Tg": ui8(9),
        ])
        #expect(try FanReader(smc).read() == [
            FanReading(
                index: 0,
                actualRPM: 1000,
                minimumRPM: 500,
                maximumRPM: 1,
                targetRPM: 9
            ),
        ])
    }

    @Test func fpe2ActualIsBigEndianUInt16Over256() throws {
        let smc = DictionarySMC(values: [
            "FNum": ui8(1),
            "F0Ac": fpe2(0x0100),
        ])
        #expect(try FanReader(smc).read() == [
            FanReading(index: 0, actualRPM: 1),
        ])
    }

    @Test func littleEndianFltBytesDecodeTo1350() throws {
        let smc = DictionarySMC(values: [
            "FNum": ui8(1),
            "F0Ac": SMCValue(type: "flt", bytes: Data([0x00, 0xc0, 0xa8, 0x44])),
        ])
        #expect(try FanReader(smc).read() == [
            FanReading(index: 0, actualRPM: 1350),
        ])
    }

    @Test func paddedFloatTypeCodeStillDecodes() throws {
        var value = flt(2400)
        value.type = "flt "
        let smc = DictionarySMC(values: [
            "FNum": ui8(1),
            "F0Ac": value,
        ])
        #expect(try FanReader(smc).read() == [
            FanReading(index: 0, actualRPM: 2400),
        ])
    }
}

private struct DictionarySMC: SMCReading {
    var values: [String: SMCValue]

    func readKey(_ key: String) throws -> SMCValue {
        guard let value = values[key] else {
            throw ReaderError.notFound(key)
        }
        return value
    }
}

private func ui8(_ value: UInt8) -> SMCValue {
    SMCValue(type: "ui8", bytes: Data([value]))
}

private func flt(_ value: Float) -> SMCValue {
    let bits = value.bitPattern
    return SMCValue(type: "flt", bytes: Data([
        UInt8(bits & 0xFF),
        UInt8((bits >> 8) & 0xFF),
        UInt8((bits >> 16) & 0xFF),
        UInt8((bits >> 24) & 0xFF),
    ]))
}

private func fpe2(_ raw: UInt16) -> SMCValue {
    SMCValue(type: "fpe2", bytes: Data([
        UInt8(raw >> 8),
        UInt8(raw & 0xFF),
    ]))
}
