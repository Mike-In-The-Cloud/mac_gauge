import Foundation
import Observation

public enum MenuBarSegment: String, CaseIterable, Sendable {
    case cpu, memory, gpu, power, fans, temperature
}

public enum MenuBarStyle: String, CaseIterable, Sendable {
    case icons, text
}

public enum TemperatureUnit: String, CaseIterable, Sendable {
    case celsius, fahrenheit
}

public enum PopoverCard: String, CaseIterable, Sendable {
    case cpu, memory, gpu, power, fans
}

/// User preferences, saved to `UserDefaults` on every change.
@MainActor
@Observable
public final class GaugeSettings {
    public static let intervals: [Int] = [1, 2, 5]
    public static let defaultSegments: [MenuBarSegment] = [.cpu, .memory, .gpu]

    public var menuBarSegments: [MenuBarSegment] {
        didSet { defaults.set(menuBarSegments.map(\.rawValue), forKey: Key.segments) }
    }
    public var menuBarStyle: MenuBarStyle {
        didSet { defaults.set(menuBarStyle.rawValue, forKey: Key.style) }
    }
    /// Seconds between samples, one of `intervals`.
    public var interval: Int {
        didSet { defaults.set(interval, forKey: Key.interval) }
    }
    public var temperatureUnit: TemperatureUnit {
        didSet { defaults.set(temperatureUnit.rawValue, forKey: Key.unit) }
    }
    /// Cards that show only their header line in the popover.
    public var collapsedCards: Set<PopoverCard> {
        didSet { defaults.set(collapsedCards.map(\.rawValue).sorted(), forKey: Key.collapsed) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    private enum Key {
        static let segments = "menuBarSegments"
        static let style = "menuBarStyle"
        static let interval = "interval"
        static let unit = "temperatureUnit"
        static let collapsed = "collapsedCards"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = (defaults.stringArray(forKey: Key.segments) ?? []).compactMap(MenuBarSegment.init(rawValue:))
        menuBarSegments = defaults.object(forKey: Key.segments) == nil ? Self.defaultSegments : saved
        menuBarStyle = defaults.string(forKey: Key.style).flatMap(MenuBarStyle.init(rawValue:)) ?? .icons
        let interval = defaults.integer(forKey: Key.interval)
        self.interval = Self.intervals.contains(interval) ? interval : 2
        temperatureUnit = defaults.string(forKey: Key.unit).flatMap(TemperatureUnit.init(rawValue:)) ?? .celsius
        collapsedCards = Set((defaults.stringArray(forKey: Key.collapsed) ?? []).compactMap(PopoverCard.init(rawValue:)))
    }

    public func isCollapsed(_ card: PopoverCard) -> Bool {
        collapsedCards.contains(card)
    }

    public func toggleCollapsed(_ card: PopoverCard) {
        if collapsedCards.remove(card) == nil {
            collapsedCards.insert(card)
        }
    }

    public func isShown(_ segment: MenuBarSegment) -> Bool {
        menuBarSegments.contains(segment)
    }

    /// Adds a hidden segment at the end, or removes a shown one.
    public func toggle(_ segment: MenuBarSegment) {
        if let index = menuBarSegments.firstIndex(of: segment) {
            menuBarSegments.remove(at: index)
        } else {
            menuBarSegments.append(segment)
        }
    }

    /// Moves a shown segment one place earlier (`-1`) or later (`+1`).
    public func move(_ segment: MenuBarSegment, by offset: Int) {
        guard let index = menuBarSegments.firstIndex(of: segment) else { return }
        let target = index + offset
        guard menuBarSegments.indices.contains(target) else { return }
        menuBarSegments.swapAt(index, target)
    }
}
