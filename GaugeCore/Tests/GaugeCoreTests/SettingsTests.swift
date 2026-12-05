import Foundation
import Testing
@testable import GaugeCore

@MainActor
private func freshDefaults() -> UserDefaults {
    let name = "GaugeSettingsTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@Test @MainActor func settingsStartWithDefaults() {
    let settings = GaugeSettings(defaults: freshDefaults())
    #expect(settings.menuBarSegments == [.cpu, .memory, .gpu])
    #expect(settings.menuBarStyle == .icons)
    #expect(settings.interval == 2)
    #expect(settings.temperatureUnit == .celsius)
}

@Test @MainActor func settingsPersistAcrossInstances() {
    let defaults = freshDefaults()
    let first = GaugeSettings(defaults: defaults)
    first.menuBarSegments = [.power, .cpu]
    first.menuBarStyle = .text
    first.interval = 5
    first.temperatureUnit = .fahrenheit

    let second = GaugeSettings(defaults: defaults)
    #expect(second.menuBarSegments == [.power, .cpu])
    #expect(second.menuBarStyle == .text)
    #expect(second.interval == 5)
    #expect(second.temperatureUnit == .fahrenheit)
}

@Test @MainActor func cardsStartExpandedAndToggle() {
    let settings = GaugeSettings(defaults: freshDefaults())
    #expect(!settings.isCollapsed(.cpu))
    settings.toggleCollapsed(.cpu)
    #expect(settings.isCollapsed(.cpu))
    #expect(!settings.isCollapsed(.memory))
    settings.toggleCollapsed(.cpu)
    #expect(!settings.isCollapsed(.cpu))
}

@Test @MainActor func collapsedCardsPersistAcrossInstances() {
    let defaults = freshDefaults()
    let first = GaugeSettings(defaults: defaults)
    first.toggleCollapsed(.power)
    first.toggleCollapsed(.fans)

    let second = GaugeSettings(defaults: defaults)
    #expect(second.collapsedCards == [.power, .fans])
}

@Test @MainActor func collapsedCardsIgnoreUnknownNames() {
    let defaults = freshDefaults()
    defaults.set(["gpu", "bogus"], forKey: "collapsedCards")
    #expect(GaugeSettings(defaults: defaults).collapsedCards == [.gpu])
}

@Test @MainActor func settingsRejectUnknownInterval() {
    let defaults = freshDefaults()
    defaults.set(7, forKey: "interval")
    #expect(GaugeSettings(defaults: defaults).interval == 2)
}

@Test @MainActor func emptySegmentListIsKept() {
    let defaults = freshDefaults()
    GaugeSettings(defaults: defaults).menuBarSegments = []
    #expect(GaugeSettings(defaults: defaults).menuBarSegments.isEmpty)
}

@Test @MainActor func toggleAndMoveSegments() {
    let settings = GaugeSettings(defaults: freshDefaults())
    settings.toggle(.gpu)
    settings.toggle(.fans)
    #expect(settings.menuBarSegments == [.cpu, .memory, .fans])
    settings.move(.fans, by: -1)
    #expect(settings.menuBarSegments == [.cpu, .fans, .memory])
    settings.move(.cpu, by: -1)
    #expect(settings.menuBarSegments == [.cpu, .fans, .memory])
}

@Test func temperatureFormatsInEitherUnit() {
    #expect(LabelFormatter.temperature(35.4) == "35°")
    #expect(LabelFormatter.temperature(35, unit: .fahrenheit) == "95°F")
    #expect(LabelFormatter.temperature(nil) == "\u{2013}")
}

@Test func agoFormatsSecondsAndMinutes() {
    let now = Date(timeIntervalSince1970: 1000)
    #expect(LabelFormatter.ago(nil, now: now) == "waiting")
    #expect(LabelFormatter.ago(now, now: now) == "now")
    #expect(LabelFormatter.ago(now.addingTimeInterval(-5), now: now) == "5 s ago")
    #expect(LabelFormatter.ago(now.addingTimeInterval(-130), now: now) == "2 min ago")
}

@Test func samplerUsesChangedInterval() async {
    let sampler = Sampler()
    await sampler.setInterval(.seconds(5))
    #expect(await sampler.interval == .seconds(5))
    await sampler.setInterval(.zero)
    #expect(await sampler.interval == .seconds(5))
}

@Test @MainActor func storeRecordsLastUpdate() {
    let store = MetricsStore()
    #expect(store.lastUpdate == nil)
    let stamp = Date(timeIntervalSince1970: 42)
    store.apply(Snapshot(timestamp: stamp))
    #expect(store.lastUpdate == stamp)
}
