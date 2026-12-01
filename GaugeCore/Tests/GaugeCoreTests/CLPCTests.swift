import Testing
@testable import GaugeCore

@Test func reportIDCombinesIndexAndKey() {
    #expect(CLPCKeys.reportID(index: 16, key: 0xD3AB_60BB) == 0x10_D3AB_60BB)
}

@Test func t6050ChannelsMatchMacmon() throws {
    let channels = try #require(CLPCKeys.channels(bundle: "com.apple.driver.AppleT6050CLPC", osMajor: 27))
    let ids = Dictionary(uniqueKeysWithValues: channels.map { ($0.rail, $0.reportID) })
    #expect(ids[.cpu] == 0x10_D3AB_60BB)
    #expect(ids[.gpu] == 0x19_27CD_4CE5)
    #expect(ids[.ane] == 0x18_8C0F_1C59)
    #expect(ids[.dram] == 0x1A_F3C8_1737)
    #expect(ids[.package] == 0x09_958C_FDA5)
}

@Test func m5BaseChannelsMatchMacmonTests() throws {
    let channels = try #require(CLPCKeys.channels(bundle: "com.apple.driver.AppleT8142CLPC", osMajor: 27))
    let ids = Dictionary(uniqueKeysWithValues: channels.map { ($0.rail, $0.reportID) })
    #expect(ids[.cpu] == 0x0000_0010_4370_8744)
    #expect(ids[.gpu] == 0x0000_0019_6A01_0933)
    #expect(ids[.ane] == 0x0000_0018_BC5E_FDF0)
    #expect(ids[.dram] == 0x0000_001A_E136_33AA)
    #expect(ids[.package] == 0x0000_0009_A65A_B9A8)
}

@Test func unknownDriverOrReleaseHasNoChannels() {
    #expect(CLPCKeys.channels(bundle: "com.apple.driver.AppleUnknownCLPC", osMajor: 27) == nil)
    #expect(CLPCKeys.channels(bundle: "AppleT6050CLPC", osMajor: 27) == nil)
    for major in [15, 26, 28] {
        #expect(CLPCKeys.channels(bundle: "com.apple.driver.AppleT6050CLPC", osMajor: major) == nil)
    }
}

@Test func clpcWattsAreJoulesPerSecondAndKeepIdleZeros() {
    let channels = [
        EnergyChannel(group: "CLPC", name: "CPU", unit: "nJ", value: 3_000_000_000),
        EnergyChannel(group: "CLPC", name: "ANE", unit: "nJ", value: 0),
        EnergyChannel(group: "Energy Model", name: "CPU Energy", unit: "mJ", value: 99_000),
    ]
    let watts = PowerReader.clpcWatts(channels, seconds: 2)
    #expect(watts[.cpu] == 1.5)
    #expect(watts[.ane] == 0)
    #expect(watts[.gpu] == nil)
}

@Test func clpcWattsNeedElapsedTimeAndDropSpikes() {
    let spike = [EnergyChannel(group: "CLPC", name: "CPU", unit: "nJ", value: 3_564_000_000_000)]
    #expect(PowerReader.clpcWatts(spike, seconds: 1).isEmpty)
    let normal = [EnergyChannel(group: "CLPC", name: "CPU", unit: "nJ", value: 1_000_000_000)]
    #expect(PowerReader.clpcWatts(normal, seconds: nil).isEmpty)
    #expect(PowerReader.clpcWatts(normal, seconds: 0).isEmpty)
}

@Test func energyBucketsIgnoreCLPCChannels() {
    let channels = [
        EnergyChannel(group: "CLPC", name: "CPU", unit: "nJ", value: 5_000_000_000),
        EnergyChannel(name: "CPU Energy", unit: "mJ", value: 1200),
    ]
    #expect(PowerReader.energyBuckets(channels).cpu == 1.2)
}
