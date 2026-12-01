public struct CPUCluster: Sendable, Equatable {
    public var name: String
    public var logicalCPUCount: Int
    public var busyFraction: Double?

    public init(name: String, logicalCPUCount: Int, busyFraction: Double? = nil) {
        self.name = name
        self.logicalCPUCount = logicalCPUCount
        self.busyFraction = busyFraction
    }
}

public struct CPUSample: Sendable, Equatable {
    public var busyFraction: Double?
    public var clusters: [CPUCluster]

    public init(busyFraction: Double? = nil, clusters: [CPUCluster] = []) {
        self.busyFraction = busyFraction
        self.clusters = clusters
    }
}
