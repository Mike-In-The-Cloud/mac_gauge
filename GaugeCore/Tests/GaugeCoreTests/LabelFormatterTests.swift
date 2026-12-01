import Testing
@testable import GaugeCore

private let dash = "\u{2013}"
private let dot = "\u{00B7}"

@Test func percentRoundsToWholeNumber() {
    #expect(LabelFormatter.percent(0.12) == "12%")
}

@Test func gigabytesUsesNoFractionAtTenOrAbove() {
    #expect(LabelFormatter.gigabytes(18 * 1_073_741_824 as UInt64) == "18G")
}

@Test func gigabytesUsesOneFractionBelowTen() {
    #expect(LabelFormatter.gigabytes(UInt64(8.5 * 1_073_741_824)) == "8.5G")
}

@Test func fanTokenOffWhenEmptyOrStopped() {
    #expect(LabelFormatter.fanToken([]) == "off")
    #expect(LabelFormatter.fanToken([FanReading(index: 0, actualRPM: 0)]) == "off")
}

@Test func fanTokenUsesRoundedMaxRPM() {
    let fans = [
        FanReading(index: 0, actualRPM: 1200),
        FanReading(index: 1, actualRPM: 2399.6),
    ]
    #expect(LabelFormatter.fanToken(fans) == "2400 rpm")
}

@Test func gigabytesDetailUsesOneDecimalAndUnit() {
    #expect(LabelFormatter.gigabytesDetail(UInt64(2.2 * 1_073_741_824)) == "2.2 GB")
    #expect(LabelFormatter.gigabytesDetail(12 * 1_073_741_824) == "12.0 GB")
    #expect(LabelFormatter.gigabytesDetail(0) == "0.0 GB")
}

@Test func fanTokenDashWhenNil() {
    #expect(LabelFormatter.fanToken(nil) == dash)
}

@Test func menuBarFullReading() {
    let snapshot = Snapshot(
        cpu: CPUSample(busyFraction: 0.12),
        memory: MemorySample(
            usedBytes: 18 * 1_073_741_824,
            totalBytes: 36 * 1_073_741_824
        ),
        gpuBusyFraction: 0.04,
        fans: [FanReading(index: 0, actualRPM: 0)]
    )
    #expect(LabelFormatter.memoryPercent(used: 18 * 1_073_741_824, total: 24 * 1_073_741_824) == "75%")
    #expect(LabelFormatter.menuBar(snapshot) == "CPU 12% \(dot) RAM 50% \(dot) GPU 4% \(dot) off")
}

@Test func menuBarAllNil() {
    #expect(LabelFormatter.menuBar(Snapshot()) == "CPU \(dash) \(dot) RAM \(dash) \(dot) GPU \(dash) \(dot) \(dash)")
}

private let fullSnapshot = Snapshot(
    cpu: CPUSample(busyFraction: 0.12),
    memory: MemorySample(usedBytes: 18 * 1_073_741_824, totalBytes: 36 * 1_073_741_824),
    gpuBusyFraction: 0.04,
    fans: [FanReading(index: 0, actualRPM: 0)],
    temperatures: [
        TemperatureReading(name: "CPU", celsius: 35.2),
        TemperatureReading(name: "Memory", celsius: 31),
        TemperatureReading(name: "GPU", celsius: 33),
    ],
    power: PowerSample(cpuWatts: 3, gpuWatts: 1, packageWatts: 7.6, systemWatts: 20)
)

@Test func menuBarValueForEachSegment() {
    let value = { LabelFormatter.menuBarValue($0, fullSnapshot, unit: .celsius) }
    #expect(value(.cpu) == "12%")
    #expect(value(.memory) == "50%")
    #expect(value(.gpu) == "4%")
    #expect(value(.power) == "8 W")
    #expect(value(.fans) == "off")
    #expect(value(.temperature) == "35°")
}

@Test func menuBarValueDashWhenMissing() {
    for segment in MenuBarSegment.allCases {
        #expect(LabelFormatter.menuBarValue(segment, Snapshot(), unit: .celsius) == dash)
    }
}

@Test func menuBarValuePowerFallsBackToCPUPlusGPU() {
    let snapshot = Snapshot(power: PowerSample(cpuWatts: 2.4, gpuWatts: 1.3))
    #expect(LabelFormatter.menuBarValue(.power, snapshot, unit: .celsius) == "4 W")
}

@Test func menuBarValueFansSpinning() {
    let snapshot = Snapshot(fans: [FanReading(index: 0, actualRPM: 2400)])
    #expect(LabelFormatter.menuBarValue(.fans, snapshot, unit: .celsius) == "2400 rpm")
}

@Test func menuBarValueTemperatureUsesHottestInUnit() {
    let snapshot = Snapshot(temperatures: [
        TemperatureReading(name: "CPU", celsius: 30),
        TemperatureReading(name: "GPU", celsius: 35),
    ])
    #expect(LabelFormatter.menuBarValue(.temperature, snapshot, unit: .fahrenheit) == "95°F")
}

@Test func menuBarTextStyleFollowsSegmentOrder() {
    let label = LabelFormatter.menuBar(
        fullSnapshot,
        segments: [.cpu, .memory, .gpu, .fans, .power, .temperature],
        style: .text,
        unit: .celsius
    )
    #expect(label == "CPU 12% \(dot) RAM 50% \(dot) GPU 4% \(dot) Fan off \(dot) Power 8 W \(dot) Temp 35°")
    let reordered = LabelFormatter.menuBar(fullSnapshot, segments: [.gpu, .cpu], style: .text, unit: .celsius)
    #expect(reordered == "GPU 4% \(dot) CPU 12%")
}

@Test func menuBarIconsStyleJoinsValuesWithTwoSpaces() {
    let label = LabelFormatter.menuBar(fullSnapshot, segments: [.memory, .cpu, .power], style: .icons, unit: .celsius)
    #expect(label == "50%  12%  8 W")
}

@Test func menuBarEmptySegmentsShowsAppName() {
    for style in MenuBarStyle.allCases {
        #expect(LabelFormatter.menuBar(fullSnapshot, segments: [], style: style, unit: .celsius) == "Gauge")
    }
}
