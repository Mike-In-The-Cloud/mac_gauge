import Foundation
import Testing
@testable import GaugeCore

@Test func joulesConvertEnergyUnits() {
    #expect(PowerReader.joules(1500, unit: "mJ") == 1.5)
    #expect(PowerReader.joules(2_000_000, unit: "uJ") == 2)
    #expect(PowerReader.joules(2_000_000, unit: "\u{00B5}J") == 2)
    #expect(PowerReader.joules(3_000_000_000, unit: "nJ") == 3)
    #expect(PowerReader.joules(4, unit: "J") == 4)
    #expect(PowerReader.joules(250, unit: "mJ ") == 0.25)
    #expect(PowerReader.joules(5, unit: "24Mticks") == nil)
}

@Test func wattsAreJoulesPerSecond() {
    #expect(PowerReader.watts(joules: 10, seconds: 2) == 5)
    #expect(PowerReader.watts(joules: 0, seconds: 1) == 0)
    #expect(PowerReader.watts(joules: 1, seconds: 0) == nil)
    #expect(PowerReader.watts(joules: 1, seconds: -1) == nil)
    #expect(PowerReader.watts(joules: -1, seconds: 1) == nil)
}

@Test func bucketsPreferTotals() {
    let channels = [
        EnergyChannel(name: "MCPU0", unit: "mJ", value: 400),
        EnergyChannel(name: "PCPU", unit: "mJ", value: 600),
        EnergyChannel(name: "CPU Energy", unit: "mJ", value: 1200),
        EnergyChannel(name: "GPU0", unit: "mJ", value: 9),
        EnergyChannel(name: "GPU Energy", unit: "nJ", value: 500_000_000),
    ]
    let buckets = PowerReader.energyBuckets(channels)
    #expect(buckets.cpu == 1.2)
    #expect(buckets.gpu == 0.5)
}

@Test func bucketsSumClustersWithoutSubComponents() {
    let channels = [
        EnergyChannel(name: "MCPU0", unit: "mJ", value: 400),
        EnergyChannel(name: "MCPU0_0", unit: "mJ", value: 100),
        EnergyChannel(name: "MCPU0_SRAM", unit: "mJ", value: 50),
        EnergyChannel(name: "PCPUDTL00", unit: "mJ", value: 70),
        EnergyChannel(name: "PCPU", unit: "mJ", value: 600),
        EnergyChannel(name: "GPU0", unit: "mJ", value: 250),
        EnergyChannel(name: "DRAM0", unit: "mJ", value: 999),
    ]
    let buckets = PowerReader.energyBuckets(channels)
    #expect(buckets.cpu == 1.0)
    #expect(buckets.gpu == 0.25)
}

@Test func bucketsAreNilWithoutChannels() {
    let buckets = PowerReader.energyBuckets([EnergyChannel(name: "DRAM0", unit: "mJ", value: 5)])
    #expect(buckets.cpu == nil)
    #expect(buckets.gpu == nil)
}

@Test func rateArmsOnFirstAdvanceThenReportsWatts() {
    var rate = EnergyRate()
    #expect(rate.update(joules: 4, at: 2) == nil)
    #expect(rate.update(joules: 6, at: 4) == 3)
    #expect(rate.update(joules: 2, at: 5) == 2)
}

@Test func rateSpreadsEnergyOverShortStalls() {
    var rate = EnergyRate(maxGap: 10)
    _ = rate.update(joules: 1, at: 0)
    #expect(rate.update(joules: 2, at: 2) == 1)
    #expect(rate.update(joules: 0, at: 4) == 1)
    #expect(rate.update(joules: 12, at: 6) == 3)
}

@Test func rateRejectsCatchUpAfterFreeze() {
    var rate = EnergyRate(maxGap: 10)
    _ = rate.update(joules: 1, at: 0)
    #expect(rate.update(joules: 2, at: 2) == 1)
    #expect(rate.update(joules: 0, at: 8) == 1)
    #expect(rate.update(joules: 0, at: 14) == nil)
    #expect(rate.update(joules: 900, at: 120) == nil)
    #expect(rate.update(joules: 4, at: 122) == 2)
}

@Test func rateNeverAdvancingStaysNil() {
    var rate = EnergyRate()
    for time in stride(from: 0.0, through: 30, by: 2) {
        #expect(rate.update(joules: 0, at: time) == nil)
    }
}

@Test func rateResetsOnMissingOrNegativeEnergy() {
    var rate = EnergyRate()
    _ = rate.update(joules: 1, at: 0)
    #expect(rate.update(joules: 2, at: 1) == 2)
    #expect(rate.update(joules: -5, at: 2) == nil)
    #expect(rate.update(joules: 2, at: 3) == nil)
    #expect(rate.update(joules: 2, at: 4) == 2)
    #expect(rate.update(joules: nil, at: 5) == nil)
    rate.reset()
    #expect(rate.update(joules: 2, at: 6) == nil)
}

@Test func amperageKeepsSign() {
    #expect(PowerReader.signedMilliamps(1500) == 1500)
    #expect(PowerReader.signedMilliamps(-1500) == -1500)
    #expect(PowerReader.signedMilliamps(Int64(UInt32.max) - 1499) == -1500)
    #expect(PowerReader.signedMilliamps(Int64(bitPattern: UInt64.max - 1499)) == -1500)
    #expect(PowerReader.signedMilliamps(0) == 0)
}

@Test func smcBatteryWattsKeepSign() {
    let charging = SMCValue(key: "B0AP", type: "si32", bytes: Data([0xc8, 0x17, 0x00, 0x00]))
    let draining = SMCValue(key: "B0AP", type: "si32", bytes: Data([0x38, 0xe8, 0xff, 0xff]))
    let absurd = SMCValue(key: "B0AP", type: "si32", bytes: Data([0x00, 0x00, 0x10, 0x00]))
    #expect(PowerReader.smcBatteryWatts(charging) == 6.088)
    #expect(PowerReader.smcBatteryWatts(draining) == -6.088)
    #expect(PowerReader.smcBatteryWatts(absurd) == nil)
    #expect(PowerReader.smcBatteryWatts(nil) == nil)
}

@Test func batteryWattsFollowCurrentDirection() {
    #expect(PowerReader.batteryWatts(millivolts: 12_000, milliamps: 1_000) == 12)
    #expect(PowerReader.batteryWatts(millivolts: 12_000, milliamps: -500) == -6)
    #expect(PowerReader.batteryWatts(millivolts: 12_000, milliamps: 0) == 0)
}
