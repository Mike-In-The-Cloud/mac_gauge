import XCTest
@testable import GaugeCore

final class CPUReaderTests: XCTestCase {
    func testStubThrowsNotImplemented() {
        XCTAssertThrowsError(try CPUReader().read()) { error in
            XCTAssertEqual(error as? ReaderError, .notImplemented("CPUReader"))
        }
    }
}
