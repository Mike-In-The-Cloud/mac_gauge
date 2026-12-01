import Testing
@testable import GaugeCore

@Test func busyFractionIsZeroWhenTicksAreEqual() {
    let ticks = [
        CPUTick(user: 4, system: 5, idle: 6, nice: 7),
        CPUTick(user: 1, system: 2, idle: 3, nice: 4),
    ]
    #expect(CPUMath.busyFraction(previous: ticks, current: ticks) == 0)
}

@Test func busyFractionIsOneWhenAllTicksAreNonIdle() {
    let previous = [
        CPUTick(user: 1, system: 2, idle: 9, nice: 4),
        CPUTick(user: 8, system: 0, idle: 3, nice: 1),
    ]
    let current = [
        CPUTick(user: 5, system: 4, idle: 9, nice: 6),
        CPUTick(user: 8, system: 3, idle: 3, nice: 2),
    ]
    #expect(CPUMath.busyFraction(previous: previous, current: current) == 1)
}

@Test func busyFractionWrapsCounterWithSubtractingOperator() {
    let previous = [CPUTick(user: .max &- 4, system: 0, idle: 0, nice: 0)]
    let current = [CPUTick(user: 5, system: 0, idle: 30, nice: 0)]
    // UInt32 &- yields a user delta of 10 against an idle delta of 30.
    #expect(CPUMath.busyFraction(previous: previous, current: current) == 0.25)
}

@Test func busyFractionIsNilWhenCountsDiffer() {
    let previous = [CPUTick(user: 1, system: 0, idle: 0, nice: 0)]
    let current = [
        CPUTick(user: 2, system: 0, idle: 0, nice: 0),
        CPUTick(user: 3, system: 0, idle: 0, nice: 0),
    ]
    #expect(CPUMath.busyFraction(previous: previous, current: current) == nil)
}

@Test func busyFractionIsNilWhenTicksAreEmpty() {
    #expect(CPUMath.busyFraction(previous: [], current: []) == nil)
}

@Test func clusterFractionsSplitsTwoClusters() {
    let previous = Array(repeating: CPUTick(user: 0, system: 0, idle: 0, nice: 0), count: 3)
    let current = [
        CPUTick(user: 1, system: 0, idle: 1, nice: 0),
        CPUTick(user: 1, system: 0, idle: 5, nice: 0),
        CPUTick(user: 0, system: 3, idle: 1, nice: 0),
    ]
    // First cluster sums to 2/8. Averaging the per-core fractions would not.
    #expect(CPUMath.clusterFractions(previous: previous, current: current, logicalCounts: [2, 1]) == [0.25, 0.75])
}

@Test func clusterFractionsIsNilWhenLogicalCountsDoNotSumToCores() {
    let ticks = [
        CPUTick(user: 1, system: 0, idle: 1, nice: 0),
        CPUTick(user: 1, system: 0, idle: 1, nice: 0),
    ]
    #expect(CPUMath.clusterFractions(previous: ticks, current: ticks, logicalCounts: [2, 2]) == nil)
}

@Test func secondLiveSampleIsInsideUnitIntervalOrMachError() throws {
    let reader = CPUReader()
    do {
        _ = try reader.read()
        let sample = try reader.read()
        let fraction = try #require(sample.busyFraction)
        #expect((0.0...1.0).contains(fraction))
    } catch {
        guard case ReaderError.mach = error else {
            Issue.record(error)
            return
        }
    }
}
