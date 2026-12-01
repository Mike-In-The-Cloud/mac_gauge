import Testing
@testable import GaugeCore

@Test func temperatureSummaryUsesHottestCPUAndGPU() {
    let readings = TemperatureSummary.readings(from: [
        ("Tp00", 35),
        ("Tp04", 34),
        ("Tg08", 32.6),
        ("Tg12", 32.2),
        ("Tm00", 33.0),
        ("Tm1M", 33.5),
        ("Tz11", 0),
        ("TTPD", -306_783_232),
        ("TB0T", 27.4),
    ])
    #expect(readings == [
        TemperatureReading(name: "CPU", celsius: 35),
        TemperatureReading(name: "Memory", celsius: 33.5),
        TemperatureReading(name: "GPU", celsius: 32.6),
    ])
}

@Test func temperatureSummaryOmitsAMissingGroup() {
    let readings = TemperatureSummary.readings(from: [("Tg08", 40)])
    #expect(readings == [TemperatureReading(name: "GPU", celsius: 40)])
}
