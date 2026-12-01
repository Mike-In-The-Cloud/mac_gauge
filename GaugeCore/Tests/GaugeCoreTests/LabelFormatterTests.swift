import Foundation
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

@Test func staleWhenNeverUpdated() {
    #expect(LabelFormatter.isStale(lastUpdate: nil, now: .now, interval: 2))
}

@Test func staleAfterThreeIntervals() {
    let now = Date(timeIntervalSince1970: 1_000)
    #expect(!LabelFormatter.isStale(lastUpdate: now.addingTimeInterval(-6), now: now, interval: 2))
    #expect(LabelFormatter.isStale(lastUpdate: now.addingTimeInterval(-6.5), now: now, interval: 2))
    #expect(!LabelFormatter.isStale(lastUpdate: now.addingTimeInterval(-14), now: now, interval: 5))
    #expect(LabelFormatter.isStale(lastUpdate: now.addingTimeInterval(-16), now: now, interval: 5))
}

@Test func historyWindowInMinutesOrSeconds() {
    #expect(LabelFormatter.historyWindow(samples: 60, interval: 1) == "Last 1 min")
    #expect(LabelFormatter.historyWindow(samples: 60, interval: 2) == "Last 2 min")
    #expect(LabelFormatter.historyWindow(samples: 60, interval: 5) == "Last 5 min")
    #expect(LabelFormatter.historyWindow(samples: 30, interval: 1) == "Last 30 s")
}

@Test func menuBarAllNil() {
    #expect(LabelFormatter.menuBar(Snapshot()) == "CPU \(dash) \(dot) RAM \(dash) \(dot) GPU \(dash) \(dot) \(dash)")
}
