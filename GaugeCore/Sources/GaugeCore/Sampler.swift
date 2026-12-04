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
extension FanReader: FanReadingSource {}

public struct SamplerSignal: Sendable {
    public let transition: Sampler.Transition
    let generation: UInt64
}

public actor Sampler {
    public enum Transition: Sendable {
        case sleep
        case wake
    }

    private let cpu: any CPUReading
    private let memory: any MemoryReading
    private let gpu: any GPUReading
    private let fan: any FanReadingSource
    private let temperatures: (any TemperatureReadingSource)?
    private let power: (any PowerReadingSource)?
    private let thermal: (any ThermalReadingSource)?
    public private(set) var interval: Duration
    private var paused = false
    private var pendingWake = false
    private var appliedGeneration: UInt64 = 0
    /// Empty fan reads in a row. A failed SMC read also looks empty, so one is not enough to stop.
    private var emptyFanReads = 0
    private static let emptyFanReadsBeforeStopping = 3
    nonisolated private let transitions = TransitionQueue()

    public init(
        cpu: any CPUReading,
        memory: any MemoryReading,
        gpu: any GPUReading,
        fan: any FanReadingSource,
        temperatures: (any TemperatureReadingSource)? = nil,
        power: (any PowerReadingSource)? = nil,
        thermal: (any ThermalReadingSource)? = nil,
        interval: Duration = .seconds(2)
    ) {
        self.cpu = cpu
        self.memory = memory
        self.gpu = gpu
        self.fan = fan
        self.temperatures = temperatures
        self.power = power
        self.thermal = thermal
        self.interval = interval
    }

    /// Live readers. `gauge-probe` calls `Sampler()` and is not part of this change.
    public init() {
        self.cpu = CPUReader()
        self.memory = MemoryReader()
        self.gpu = GPUReader()
        self.fan = FanReader()
        self.temperatures = TemperatureReader()
        self.power = PowerReader()
        self.thermal = ThermalReader()
        self.interval = .seconds(2)
    }

    public func sampleOnce() async -> Snapshot {
        // A wake recorded after `run` decides to sample still clears ticks
        // before this read. No await sits between the reset and `cpu.read()`.
        prepareForSample()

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
        if emptyFanReads >= Self.emptyFanReadsBeforeStopping {
            fans = []
        } else {
            do {
                fans = try fan.read()
            } catch {
                fans = nil
            }
            emptyFanReads = fans?.isEmpty == true ? emptyFanReads + 1 : 0
        }

        let temperatures: [TemperatureReading]?
        if let reader = self.temperatures {
            do {
                temperatures = try reader.read()
            } catch {
                temperatures = nil
            }
        } else {
            temperatures = nil
        }

        let power = try? self.power?.read()
        let thermal = try? self.thermal?.read()

        return Snapshot(
            timestamp: .now,
            cpu: cpuSample,
            memory: memorySample,
            gpuBusyFraction: gpuSample,
            fans: fans,
            temperatures: temperatures,
            power: power,
            thermal: thermal
        )
    }

    public func run(_ onSnapshot: @Sendable (Snapshot) -> Void) async {
        let clock = ContinuousClock()
        while !Task.isCancelled {
            prepareForSample()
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

    /// Records a sleep or wake. Does not touch the sampler. `run` applies the
    /// queue in signal order at the start of the next iteration.
    @discardableResult
    public nonisolated func record(_ transition: Transition) -> SamplerSignal {
        transitions.record(transition)
    }

    /// Applies one recorded transition. A sleep signaled before a wake that
    /// has already been applied does not pause.
    func apply(_ signal: SamplerSignal) {
        transitions.remove(generation: signal.generation)
        guard signal.generation > appliedGeneration else { return }
        appliedGeneration = signal.generation
        switch signal.transition {
        case .sleep:
            paused = true
        case .wake:
            paused = false
            pendingWake = true
        }
    }

    /// Takes effect from the next sleep in `run`.
    public func setInterval(_ interval: Duration) {
        guard interval > .zero else { return }
        self.interval = interval
    }

    public func setPaused(_ paused: Bool) {
        self.paused = paused
    }

    public func noteWake() {
        cpu.reset()
    }

    private func applyQueuedTransitions() {
        for signal in transitions.drain() {
            apply(signal)
        }
    }

    private func prepareForSample() {
        applyQueuedTransitions()
        if pendingWake {
            cpu.reset()
            power?.reset()
            temperatures?.reset()
            emptyFanReads = 0
            pendingWake = false
        }
    }
}

/// Ordered sleep/wake signals. Notification handlers only append.
private final class TransitionQueue: @unchecked Sendable {
    private let lock = NSLock()
    private var nextGeneration: UInt64 = 0
    private var pending: [SamplerSignal] = []

    func record(_ transition: Sampler.Transition) -> SamplerSignal {
        lock.lock()
        defer { lock.unlock() }
        nextGeneration += 1
        let signal = SamplerSignal(transition: transition, generation: nextGeneration)
        pending.append(signal)
        return signal
    }

    func remove(generation: UInt64) {
        lock.lock()
        defer { lock.unlock() }
        pending.removeAll { $0.generation == generation }
    }

    func drain() -> [SamplerSignal] {
        lock.lock()
        defer { lock.unlock() }
        let queued = pending
        pending.removeAll()
        return queued
    }
}
