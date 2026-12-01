import Foundation

public protocol CPUReading: Sendable {
    func read() throws -> CPUSample
    func reset()
}

public protocol MemoryReading: Sendable {
    func read() throws -> MemorySample
    func reset()
}

public protocol GPUReading: Sendable {
    func read() throws -> Double
    func reset()
}

public protocol FanReadingSource: Sendable {
    func read() throws -> [FanReading]
    func reset()
}

extension CPUReader: CPUReading {}
extension MemoryReader: MemoryReading {}
extension GPUReader: GPUReading {}

/// The fan stub still returns RPM numbers. `Snapshot.fans` stores `FanReading`.
private struct LiveFanSource: FanReadingSource {
    private let reader = FanReader()

    func read() throws -> [FanReading] {
        try reader.read().enumerated().map { index, rpm in
            FanReading(index: index, actualRPM: rpm)
        }
    }

    func reset() {
        reader.reset()
    }
}

public actor Sampler {
    private let cpu: any CPUReading
    private let memory: any MemoryReading
    private let gpu: any GPUReading
    private let fan: any FanReadingSource
    private let interval: Duration
    private var paused = false

    public init(
        cpu: any CPUReading,
        memory: any MemoryReading,
        gpu: any GPUReading,
        fan: any FanReadingSource,
        interval: Duration = .seconds(2)
    ) {
        self.cpu = cpu
        self.memory = memory
        self.gpu = gpu
        self.fan = fan
        self.interval = interval
    }

    /// Live readers. `gauge-probe` calls `Sampler()` and is not part of this change.
    public init() {
        self.cpu = CPUReader()
        self.memory = MemoryReader()
        self.gpu = GPUReader()
        self.fan = LiveFanSource()
        self.interval = .seconds(2)
    }

    public func sampleOnce() async -> Snapshot {
        let cpuSample: CPUSample?
        do {
            cpuSample = try cpu.read()
        } catch {
            cpuSample = nil
        }

        let memorySample: MemorySample?
        do {
            memorySample = try memory.read()
        } catch {
            memorySample = nil
        }

        let gpuSample: Double?
        do {
            gpuSample = try gpu.read()
        } catch {
            gpuSample = nil
        }

        let fans: [FanReading]?
        do {
            fans = try fan.read()
        } catch {
            fans = nil
        }

        return Snapshot(
            timestamp: .now,
            cpu: cpuSample,
            memory: memorySample,
            gpuBusyFraction: gpuSample,
            fans: fans
        )
    }

    public func run(_ onSnapshot: @Sendable (Snapshot) -> Void) async {
        let clock = ContinuousClock()
        while !Task.isCancelled {
            if !paused {
                onSnapshot(await sampleOnce())
            }
            do {
                try await clock.sleep(for: interval)
            } catch {
                break
            }
        }
    }

    public func setPaused(_ paused: Bool) {
        self.paused = paused
    }

    public func noteWake() {
        cpu.reset()
    }
}
