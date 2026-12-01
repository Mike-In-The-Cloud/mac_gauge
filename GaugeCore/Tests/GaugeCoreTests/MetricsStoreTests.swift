import Testing
@testable import GaugeCore

@Test @MainActor func nilSnapshotAppendsNothing() {
    let store = MetricsStore()
    store.apply(Snapshot())
    #expect(store.cpuHistory.isEmpty)
    #expect(store.memoryHistory.isEmpty)
    #expect(store.gpuHistory.isEmpty)
    #expect(store.fanHistory.isEmpty)
    #expect(store.label == "CPU \u{2013} \u{00B7} RAM \u{2013} \u{00B7} GPU \u{2013} \u{00B7} \u{2013}")
}

@Test @MainActor func cpuHistoryKeepsSixtyAndDropsOldest() {
    let store = MetricsStore()
    for index in 0..<70 {
        store.apply(Snapshot(cpu: CPUSample(busyFraction: Double(index))))
    }
    #expect(MetricsStore.historyCapacity == 60)
    #expect(store.cpuHistory.count == 60)
    #expect(store.cpuHistory.first == 10)
    #expect(store.cpuHistory.last == 69)
    #expect(store.snapshot.cpu?.busyFraction == 69)
}

@Test @MainActor func memoryHistoryIsUsedFraction() {
    let store = MetricsStore()
    store.apply(Snapshot(memory: MemorySample(usedBytes: 25, totalBytes: 100)))
    #expect(store.memoryHistory == [0.25])
}

@Test @MainActor func zeroTotalMemoryAppendsNothing() {
    let store = MetricsStore()
    store.apply(Snapshot(memory: MemorySample(usedBytes: 10, totalBytes: 0)))
    #expect(store.memoryHistory.isEmpty)
}

@Test @MainActor func nilCPUFractionAppendsNothing() {
    let store = MetricsStore()
    store.apply(Snapshot(cpu: CPUSample()))
    #expect(store.cpuHistory.isEmpty)
}

@Test @MainActor func gpuHistoryStoresBusyFraction() {
    let store = MetricsStore()
    store.apply(Snapshot(gpuBusyFraction: 0.04))
    #expect(store.gpuHistory == [0.04])
}

@Test @MainActor func fanHistoryIsMaxRPM() {
    let store = MetricsStore()
    store.apply(
        Snapshot(fans: [
            FanReading(index: 0, actualRPM: 1200),
            FanReading(index: 1, actualRPM: 2400),
        ])
    )
    #expect(store.fanHistory == [2400])
}

@Test @MainActor func powerHistoryCombinesCPUAndGPU() {
    let store = MetricsStore()
    store.apply(Snapshot(power: PowerSample(cpuWatts: 3.5, gpuWatts: 1.25, batteryWatts: -9)))
    store.apply(Snapshot(power: PowerSample(cpuWatts: nil, gpuWatts: 2, batteryWatts: nil)))
    store.apply(Snapshot(power: PowerSample(batteryWatts: 12)))
    store.apply(Snapshot())
    #expect(store.powerHistory == [4.75, 2])
}

@Test @MainActor func powerHistoryPrefersPackageThenSystem() {
    let store = MetricsStore()
    store.apply(Snapshot(power: PowerSample(cpuWatts: 2, gpuWatts: 1, packageWatts: 4, systemWatts: 9)))
    store.apply(Snapshot(power: PowerSample(cpuWatts: 2, gpuWatts: 1, systemWatts: 9)))
    #expect(store.powerHistory == [4, 9])
}

@Test @MainActor func emptyFansAppendNothing() {
    let store = MetricsStore()
    store.apply(Snapshot(fans: []))
    #expect(store.fanHistory.isEmpty)
}
