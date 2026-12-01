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

    @Test func unknownTypeReturnsNil() {
        #expect(SMCDecode.value(type: "unknown", bytes: [0]) == nil)
    }
}
