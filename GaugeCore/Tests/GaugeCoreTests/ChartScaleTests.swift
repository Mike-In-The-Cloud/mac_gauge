import Testing
@testable import GaugeCore

@Test func chartScaleZoomsToFitLowValues() {
    #expect(ChartScale.upperBound(for: []) == 0.2)
    #expect(ChartScale.upperBound(for: [0.05, 0.13]) == 0.2)
    #expect(ChartScale.upperBound(for: [0.17]) == 0.5)
    #expect(ChartScale.upperBound(for: [0.45]) == 1)
    #expect(ChartScale.upperBound(for: [1.0]) == 1)
}
