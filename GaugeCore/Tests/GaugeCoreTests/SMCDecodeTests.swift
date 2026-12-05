import Testing
@testable import GaugeCore

@Suite
struct SMCDecodeTests {
    @Test func ui8DecodesByteTwo() {
        #expect(SMCDecode.value(type: "ui8", bytes: [2]) == 2.0)
        #expect(SMCDecode.value(type: "ui8 ", bytes: [2]) == 2.0)
    }

    @Test func fltDecodesLittleEndian2400() {
        #expect(SMCDecode.value(type: "flt", bytes: [0x00, 0x00, 0x16, 0x45]) == 2400.0)
        #expect(SMCDecode.value(type: "flt ", bytes: [0x00, 0x00, 0x16, 0x45]) == 2400.0)
    }

    @Test func fltDecodesLittleEndian1350() {
        #expect(SMCDecode.value(type: "flt", bytes: [0x00, 0xc0, 0xa8, 0x44]) == 1350.0)
    }

    @Test func fpe2DecodesBigEndian2400Bytes() {
        // 0x0100 is 1.0. The bytes of 2400 are 0x0960, which is 2400 / 256.
        #expect(SMCDecode.value(type: "fpe2", bytes: [0x01, 0x00]) == 1.0)
        #expect(SMCDecode.value(type: "fpe2", bytes: [0x09, 0x60]) == 2400.0 / 256.0)
    }

    @Test func si32DecodesLittleEndianSigned() {
        // B0AP read 6088 mW on this Mac while charging.
        #expect(SMCDecode.value(type: "si32", bytes: [0xc8, 0x17, 0x00, 0x00]) == 6088.0)
        #expect(SMCDecode.value(type: "si32", bytes: [0x38, 0xe8, 0xff, 0xff]) == -6088.0)
        #expect(SMCDecode.value(type: "si32", bytes: [0x00, 0x00]) == nil)
    }

    @Test func unknownTypeReturnsNil() {
        #expect(SMCDecode.value(type: "unknown", bytes: [0]) == nil)
    }
}
