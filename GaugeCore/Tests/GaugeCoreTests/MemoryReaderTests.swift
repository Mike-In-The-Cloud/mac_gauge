import XCTest
@testable import GaugeCore

final class MemoryReaderTests: XCTestCase {
    func testStubThrowsNotImplemented() {
        XCTAssertThrowsError(try MemoryReader().read()) { error in
            XCTAssertEqual(error as? ReaderError, .notImplemented("MemoryReader"))
        }
    }
}
