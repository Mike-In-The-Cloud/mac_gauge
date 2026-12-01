import Foundation
import IOKit

/// Max IOAccelerator `Device Utilization %`, divided by 100.
public final class GPUReader: Reader, @unchecked Sendable {
    public typealias Value = Double

    public init() {}

    public func read() throws -> Double {
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IOAccelerator"),
            &iterator
        )
        guard result == KERN_SUCCESS else {
            throw ReaderError.notFound("IOAccelerator")
        }
        defer {
            if iterator != 0 {
                IOObjectRelease(iterator)
            }
        }

        var fractions: [Double] = []
        while iterator != 0 {
            let entry = IOIteratorNext(iterator)
            if entry == 0 {
                break
            }
            defer { IOObjectRelease(entry) }

            guard
                let stats = IORegistryEntryCreateCFProperty(
                    entry,
                    "PerformanceStatistics" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue() as? [String: Any]
            else {
                continue
            }

            do {
                fractions.append(try GPUStats.utilization(from: stats))
            } catch ReaderError.notFound {
                continue
            }
        }

        guard !fractions.isEmpty else {
            throw ReaderError.notFound("Device Utilization %")
        }
        return GPUStats.maxUtilization(fractions)
    }
}
