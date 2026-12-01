import Foundation
import Testing
@testable import GaugeCore

private func flt(_ value: Float) -> SMCValue {
    let bits = value.bitPattern
    let bytes = [UInt8(bits & 0xFF), UInt8((bits >> 8) & 0xFF), UInt8((bits >> 16) & 0xFF), UInt8(bits >> 24)]
    return SMCValue(key: "PSTR", type: "flt", bytes: Data(bytes))
}

@Test func smcWattsDecodesLittleEndianFloat() {
    #expect(PowerReader.smcWatts(flt(16.5)) == 16.5)
    #expect(PowerReader.smcWatts(flt(0)) == 0)
}

@Test func smcWattsRejectsMissingAndOutOfRange() {
    #expect(PowerReader.smcWatts(nil) == nil)
    #expect(PowerReader.smcWatts(flt(-1)) == nil)
    #expect(PowerReader.smcWatts(flt(3564)) == nil)
    #expect(PowerReader.smcWatts(flt(.nan)) == nil)
    #expect(PowerReader.smcWatts(SMCValue(type: "ch8*", bytes: Data([1, 2, 3, 4]))) == nil)
}
