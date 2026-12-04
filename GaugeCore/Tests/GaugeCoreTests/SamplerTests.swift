import Foundation
import Testing
@testable import GaugeCore

@Test func sampleOnceNilsOnlyTheReaderThatThrows() async {
    let cpuValue = CPUSample(
        busyFraction: 0.12,
        clusters: [CPUCluster(name: "P", logicalCPUCount: 4, busyFraction: 0.12)]
    )
    let memoryValue = MemorySample(usedBytes: 3, totalBytes: 8, pressure: .critical)
    let fans = [FanReading(index: 0, actualRPM: 2400, maximumRPM: 6000)]
    let sampler = Sampler(
        cpu: ScriptedCPU([cpuValue]),
        memory: ScriptedMemory([memoryValue]),
        gpu: ThrowingGPU(),
        fan: ScriptedFan([fans]),
        interval: .seconds(2)
    )

    let snapshot = await sampler.sampleOnce()

    #expect(snapshot.cpu == cpuValue)
    #expect(snapshot.memory == memoryValue)
    #expect(snapshot.gpuBusyFraction == nil)
    #expect(snapshot.fans == fans)
}

@Test func noteWakeResetsCPUBeforeTheNextRead() async {
    let cpu = ScriptedCPU([
        CPUSample(busyFraction: nil),
        CPUSample(busyFraction: 0.4),
    ])
    let sampler = Sampler(
        cpu: cpu,
        memory: ScriptedMemory([MemorySample(usedBytes: 1, totalBytes: 2)]),
        gpu: ScriptedGPU([0.1]),
        fan: ScriptedFan([[FanReading(index: 0, actualRPM: 0)]]),
        interval: .seconds(2)
    )

    let first = await sampler.sampleOnce()
    #expect(first.cpu?.busyFraction == nil)
    #expect(cpu.resetLog == [false])

    await sampler.noteWake()
    let second = await sampler.sampleOnce()
    #expect(second.cpu?.busyFraction == 0.4)
    #expect(cpu.resetLog == [false, true])
}

@Test func staleSleepAfterAppliedWakeDoesNotPauseAndResetsCPU() async throws {
    let cpu = ScriptedCPU([CPUSample(busyFraction: 0.55)])
    let log = SnapshotLog()
    let sampler = Sampler(
        cpu: cpu,
        memory: ScriptedMemory([MemorySample(usedBytes: 1, totalBytes: 2)]),
        gpu: ScriptedGPU([0.1]),
        fan: ScriptedFan([[FanReading(index: 0, actualRPM: 0)]]),
        interval: .seconds(30)
    )

    let sleep = sampler.record(.sleep)
    let wake = sampler.record(.wake)
    await sampler.apply(wake)
    await sampler.apply(sleep)

    let task = Task {
        await sampler.run { log.append($0) }
    }

    try await Task.sleep(for: .milliseconds(500))
    #expect(log.count == 1)
    #expect(log.all.first?.cpu?.busyFraction == 0.55)
    #expect(cpu.resetLog == [true])

    task.cancel()
    await task.value
}

@Test func queuedSleepThenWakeResetsCPUBeforeTheNextSample() async throws {
    let cpu = ScriptedCPU([CPUSample(busyFraction: 0.33)])
    let log = SnapshotLog()
    let sampler = Sampler(
        cpu: cpu,
        memory: ScriptedMemory([MemorySample(usedBytes: 1, totalBytes: 2)]),
        gpu: ScriptedGPU([0.1]),
        fan: ScriptedFan([[FanReading(index: 0, actualRPM: 0)]]),
        interval: .seconds(30)
    )

    sampler.record(.sleep)
    sampler.record(.wake)

    let task = Task {
        await sampler.run { log.append($0) }
    }

    try await Task.sleep(for: .milliseconds(500))
    #expect(log.count == 1)
    #expect(cpu.resetLog == [true])

    task.cancel()
    await task.value
}

@Test func runEmitsASnapshotBeforeTheInterval() async throws {
    let log = SnapshotLog()
    let sampler = Sampler(
        cpu: ScriptedCPU([CPUSample(busyFraction: 0.5)]),
        memory: ScriptedMemory([MemorySample(usedBytes: 2, totalBytes: 4)]),
        gpu: ScriptedGPU([0.25]),
        fan: ScriptedFan([[FanReading(index: 1, actualRPM: 1800)]]),
        interval: .seconds(30)
    )
    let task = Task {
        await sampler.run { log.append($0) }
    }

    try await Task.sleep(for: .milliseconds(500))
    #expect(log.count == 1)
    #expect(log.all.first?.cpu?.busyFraction == 0.5)
    #expect(log.all.first?.gpuBusyFraction == 0.25)

    task.cancel()
    await task.value
}

@Test func runSkipsReadersWhilePaused() async throws {
    let cpu = ScriptedCPU([CPUSample(busyFraction: 0.2)])
    let memory = ScriptedMemory([MemorySample(usedBytes: 1, totalBytes: 4)])
    let gpu = ScriptedGPU([0.3])
    let fan = ScriptedFan([[FanReading(index: 0, actualRPM: 1000)]])
    let sampler = Sampler(
        cpu: cpu,
        memory: memory,
        gpu: gpu,
        fan: fan,
        interval: .milliseconds(20)
    )

    await sampler.setPaused(true)
    let task = Task {
        await sampler.run { _ in }
    }

    try await Task.sleep(for: .milliseconds(80))
    #expect(cpu.readCount == 0)
    #expect(memory.readCount == 0)
    #expect(gpu.readCount == 0)
    #expect(fan.readCount == 0)

    await sampler.setPaused(false)
    try await Task.sleep(for: .milliseconds(200))
    #expect(cpu.readCount > 0)
    #expect(memory.readCount > 0)
    #expect(gpu.readCount > 0)
    #expect(fan.readCount > 0)

    task.cancel()
    await task.value
}

private func fanSampler(_ fan: ScriptedFan) -> Sampler {
    Sampler(
        cpu: ScriptedCPU([CPUSample(busyFraction: 0.1)]),
        memory: ScriptedMemory([MemorySample(usedBytes: 1, totalBytes: 2)]),
        gpu: ScriptedGPU([0.1]),
        fan: fan,
        interval: .seconds(2)
    )
}

@Test func samplerStopsReadingFansAfterThreeEmptyReads() async {
    let fan = ScriptedFan([[]])
    let sampler = fanSampler(fan)
    for _ in 0..<5 {
        #expect(await sampler.sampleOnce().fans == [])
    }
    #expect(fan.readCount == 3)
}

@Test func samplerKeepsReadingFansWhenOneAppears() async {
    let spinning = [FanReading(index: 0, actualRPM: 1350)]
    let fan = ScriptedFan([[], [], spinning, [], [], spinning])
    let sampler = fanSampler(fan)
    for _ in 0..<6 {
        _ = await sampler.sampleOnce()
    }
    #expect(fan.readCount == 6)
}

@Test func wakeRechecksForFans() async {
    let fan = ScriptedFan([[]])
    let sampler = fanSampler(fan)
    for _ in 0..<4 {
        _ = await sampler.sampleOnce()
    }
    #expect(fan.readCount == 3)
    sampler.record(.wake)
    _ = await sampler.sampleOnce()
    #expect(fan.readCount == 4)
}

private final class ScriptedCPU: CPUReading, @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [CPUSample]
    private var resetArmed = false
    private var resetSeenAtRead: [Bool] = []
    private var reads = 0

    init(_ samples: [CPUSample]) {
        self.samples = samples
    }

    func read() throws -> CPUSample {
        lock.lock()
        defer { lock.unlock() }
        reads += 1
        resetSeenAtRead.append(resetArmed)
        resetArmed = false
        if samples.count > 1 {
            return samples.removeFirst()
        }
        return samples.first ?? CPUSample(busyFraction: nil)
    }

    func reset() {
        lock.lock()
        resetArmed = true
        lock.unlock()
    }

    var readCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return reads
    }

    var resetLog: [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return resetSeenAtRead
    }
}

private final class ScriptedMemory: MemoryReading, @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [MemorySample]
    private var reads = 0

    init(_ samples: [MemorySample]) {
        self.samples = samples
    }

    func read() throws -> MemorySample {
        lock.lock()
        defer { lock.unlock() }
        reads += 1
        if samples.count > 1 {
            return samples.removeFirst()
        }
        return samples.first ?? MemorySample(usedBytes: 0, totalBytes: 1)
    }

    func reset() {}

    var readCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return reads
    }
}

private final class ScriptedGPU: GPUReading, @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [Double]
    private var reads = 0

    init(_ samples: [Double]) {
        self.samples = samples
    }

    func read() throws -> Double {
        lock.lock()
        defer { lock.unlock() }
        reads += 1
        if samples.count > 1 {
            return samples.removeFirst()
        }
        return samples.first ?? 0
    }

    func reset() {}

    var readCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return reads
    }
}

private final class ThrowingGPU: GPUReading, @unchecked Sendable {
    func read() throws -> Double {
        throw ReaderError.notFound("gpu")
    }

    func reset() {}
}

private final class ScriptedFan: FanReadingSource, @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [[FanReading]]
    private var reads = 0

    init(_ samples: [[FanReading]]) {
        self.samples = samples
    }

    func read() throws -> [FanReading] {
        lock.lock()
        defer { lock.unlock() }
        reads += 1
        if samples.count > 1 {
            return samples.removeFirst()
        }
        return samples.first ?? []
    }

    func reset() {}

    var readCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return reads
    }
}

private final class SnapshotLog: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [Snapshot] = []

    func append(_ snapshot: Snapshot) {
        lock.lock()
        items.append(snapshot)
        lock.unlock()
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return items.count
    }

    var all: [Snapshot] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }
}
