public struct CPUTick: Equatable, Sendable {
    public var user, system, idle, nice: UInt32

    public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

public enum CPUMath {
    /// Busy ticks are user + system + nice. Total adds idle. Nil when the arrays differ or are empty.
    public static func busyFraction(previous: [CPUTick], current: [CPUTick]) -> Double? {
        guard !previous.isEmpty, previous.count == current.count else { return nil }
        var busy: UInt64 = 0
        var total: UInt64 = 0
        for (before, now) in zip(previous, current) {
            let user = UInt64(now.user &- before.user)
            let system = UInt64(now.system &- before.system)
            let idle = UInt64(now.idle &- before.idle)
            let nice = UInt64(now.nice &- before.nice)
            busy += user + system + nice
            total += user + system + idle + nice
        }
        guard total > 0 else { return 0 }
        return Double(busy) / Double(total)
    }

    /// One busy fraction per cluster slice. Nil when `logicalCounts` does not sum to `current.count`.
    public static func clusterFractions(
        previous: [CPUTick],
        current: [CPUTick],
        logicalCounts: [Int]
    ) -> [Double]? {
        guard logicalCounts.allSatisfy({ $0 >= 0 }) else { return nil }
        guard logicalCounts.reduce(0, +) == current.count else { return nil }
        guard previous.count == current.count else { return nil }
        var offset = 0
        var fractions: [Double] = []
        fractions.reserveCapacity(logicalCounts.count)
        for count in logicalCounts {
            let end = offset + count
            guard let fraction = busyFraction(
                previous: Array(previous[offset..<end]),
                current: Array(current[offset..<end])
            ) else {
                return nil
            }
            fractions.append(fraction)
            offset = end
        }
        return fractions
    }
}
