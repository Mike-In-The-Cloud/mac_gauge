import Foundation

/// Owns the 2 s sample loop. Stub only — real Task + ContinuousClock land later.
public actor Sampler {
    public init() {}

    public func sampleOnce() async -> Snapshot {
        Snapshot()
    }
}
