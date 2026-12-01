import Darwin
import Foundation
import os

/// App + wired + compressed via `host_statistics64`, plus the latest memory-pressure event.
public final class MemoryReader: Reader, @unchecked Sendable {
    public typealias Value = MemorySample

    private let pressure = OSAllocatedUnfairLock<MemoryPressure>(initialState: .normal)
    private let pressureSource: any DispatchSourceMemoryPressure

    public init() {
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.normal, .warning, .critical],
            queue: DispatchQueue(label: "GaugeCore.MemoryReader.pressure", qos: .utility)
        )
        pressureSource = source
        source.setEventHandler { [weak self] in
            let level = Self.pressureLevel(source.data)
            self?.pressure.withLock { $0 = level }
        }
        source.resume()
    }

    deinit {
        pressureSource.cancel()
    }

    public func read() throws -> MemorySample {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        var stats = vm_statistics64()
        // `HOST_VM_INFO64_COUNT` is a sizeof macro Swift does not import.
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { throw ReaderError.mach(result) }

        let counts = MemoryPageCounts(
            internalPages: UInt64(stats.internal_page_count),
            purgeablePages: UInt64(stats.purgeable_count),
            wiredPages: UInt64(stats.wire_count),
            compressedPages: UInt64(stats.compressor_page_count)
        )
        let pageSize = UInt64(vm_kernel_page_size)
        return MemorySample(
            usedBytes: MemoryMath.usedBytes(counts, pageSize: pageSize),
            totalBytes: ProcessInfo.processInfo.physicalMemory,
            pressure: pressure.withLock { $0 },
            swapUsedBytes: Self.swapUsedBytes(),
            compressedBytes: MemoryMath.compressedBytes(counts, pageSize: pageSize)
        )
    }

    /// 0 when `vm.swapusage` is unavailable; swap never fails the sample.
    private static func swapUsedBytes() -> UInt64 {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return 0 }
        return usage.xsu_used
    }

    private static func pressureLevel(
        _ event: DispatchSource.MemoryPressureEvent
    ) -> MemoryPressure {
        if event.contains(.critical) { return .critical }
        if event.contains(.warning) { return .warning }
        return .normal
    }
}
