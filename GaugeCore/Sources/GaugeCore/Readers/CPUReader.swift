import Darwin

/// Whole-machine and per-cluster CPU busy fractions via `host_processor_info`.
public final class CPUReader: Reader, @unchecked Sendable {
    public typealias Value = CPUSample

    private let host = mach_host_self()
    private var previous: [CPUTick] = []

    public init() {}

    deinit {
        mach_port_deallocate(mach_task_self_, host)
    }

    public func reset() {
        previous = []
    }

    public func read() throws -> CPUSample {
        let topology = try clusterTopology()
        let current = try processorTicks()
        let busy = CPUMath.busyFraction(previous: previous, current: current)
        let fractions = CPUMath.clusterFractions(
            previous: previous,
            current: current,
            logicalCounts: topology.map(\.logicalCPUCount)
        )
        previous = current

        let clusters: [CPUCluster]
        if let fractions {
            clusters = zip(topology, fractions).map { cluster, fraction in
                CPUCluster(
                    name: cluster.name,
                    logicalCPUCount: cluster.logicalCPUCount,
                    busyFraction: fraction
                )
            }
        } else {
            clusters = topology
        }
        return CPUSample(busyFraction: busy, clusters: clusters)
    }

    private func processorTicks() throws -> [CPUTick] {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let kr = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard kr == KERN_SUCCESS, let info else { throw ReaderError.mach(kr) }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: info),
                vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
            )
        }

        let count = Int(cpuCount)
        guard count > 0 else { return [] }
        let wordsPerCPU = MemoryLayout<processor_cpu_load_info>.stride / MemoryLayout<integer_t>.stride
        guard Int(infoCount) >= count * wordsPerCPU else { throw ReaderError.mach(KERN_FAILURE) }
        return info.withMemoryRebound(to: processor_cpu_load_info.self, capacity: count) { pointer in
            (0..<count).map { index in
                let ticks = pointer[index].cpu_ticks
                return CPUTick(user: ticks.0, system: ticks.1, idle: ticks.2, nice: ticks.3)
            }
        }
    }

    private func clusterTopology() throws -> [CPUCluster] {
        let levels = try sysctlInteger("hw.nperflevels")
        guard levels > 0 else { return [] }
        var clusters: [CPUCluster] = []
        clusters.reserveCapacity(levels)
        for level in 0..<levels {
            let name = try sysctlString("hw.perflevel\(level).name")
            let logicalCPUCount = try sysctlInteger("hw.perflevel\(level).logicalcpu")
            clusters.append(CPUCluster(name: name, logicalCPUCount: logicalCPUCount))
        }
        return clusters
    }

    private func sysctlInteger(_ name: String) throws -> Int {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0 else { throw ReaderError.notFound(name) }
        if size == MemoryLayout<Int32>.size {
            var value: Int32 = 0
            guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { throw ReaderError.notFound(name) }
            return Int(value)
        }
        if size == MemoryLayout<Int64>.size {
            var value: Int64 = 0
            guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { throw ReaderError.notFound(name) }
            return Int(value)
        }
        throw ReaderError.notFound(name)
    }

    private func sysctlString(_ name: String) throws -> String {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { throw ReaderError.notFound(name) }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { throw ReaderError.notFound(name) }
        return String(cString: buffer)
    }
}
