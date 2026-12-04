import Foundation

public enum LabelFormatter {
    public static func percent(_ fraction: Double) -> String {
        let n = Int((fraction * 100).rounded())
        return "\(n)%"
    }

    public static func gigabytes(_ bytes: UInt64) -> String {
        let value = Double(bytes) / 1_073_741_824
        if value >= 10 {
            return "\(Int(value.rounded()))G"
        }
        let scaled = Int((value * 10).rounded())
        let whole = scaled / 10
        let fractionDigit = abs(scaled % 10)
        return "\(whole).\(fractionDigit)G"
    }

    /// Always one decimal with a unit, for example `2.2 GB`.
    public static func gigabytesDetail(_ bytes: UInt64) -> String {
        let scaled = Int((Double(bytes) / 1_073_741_824 * 10).rounded())
        return "\(scaled / 10).\(scaled % 10) GB"
    }

    public static func fanToken(_ fans: [FanReading]?) -> String {
        guard let fans else {
            return "\u{2013}"
        }
        if fans.isEmpty || fans.allSatisfy({ $0.actualRPM == 0 }) {
            return "off"
        }
        let maxRPM = fans.map(\.actualRPM).max() ?? 0
        return "\(Int(maxRPM.rounded())) rpm"
    }

    /// Used and installed memory, for example `16G/24G`. Used alone when the total is unknown.
    public static func memoryUsage(used: UInt64, total: UInt64) -> String {
        guard total > 0 else { return gigabytes(used) }
        return "\(gigabytes(used))/\(gigabytes(total))"
    }

    /// Used memory as a percentage of the memory installed in the machine.
    public static func memoryPercent(used: UInt64, total: UInt64) -> String {
        guard total > 0 else { return "\u{2013}" }
        return percent(Double(used) / Double(total))
    }

    /// Whole degrees in `unit`, for example `35°` or `95°F`. A dash when unknown.
    public static func temperature(_ celsius: Double?, unit: TemperatureUnit = .celsius) -> String {
        guard let celsius else { return "\u{2013}" }
        switch unit {
        case .celsius: return "\(Int(celsius.rounded()))°"
        case .fahrenheit: return "\(Int((celsius * 9 / 5 + 32).rounded()))°F"
        }
    }

    /// How long ago `date` was: `now`, `5 s ago`, or `2 min ago`.
    public static func ago(_ date: Date?, now: Date) -> String {
        guard let date else { return "waiting" }
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 1 { return "now" }
        if seconds < 60 { return "\(seconds) s ago" }
        return "\(seconds / 60) min ago"
    }

    /// The chosen segments, without Fans on a Mac that has none (`fans` is empty).
    public static func visibleSegments(_ segments: [MenuBarSegment], fans: [FanReading]?) -> [MenuBarSegment] {
        fans?.isEmpty == true ? segments.filter { $0 != .fans } : segments
    }

    /// Word that names `segment` in the text-style menu bar label.
    public static func menuBarName(_ segment: MenuBarSegment) -> String {
        switch segment {
        case .cpu: "CPU"
        case .memory: "RAM"
        case .gpu: "GPU"
        case .power: "Power"
        case .fans: "Fan"
        case .temperature: "Temp"
        }
    }

    /// Value shown for `segment` in the menu bar. A dash when unknown.
    public static func menuBarValue(_ segment: MenuBarSegment, _ snapshot: Snapshot, unit: TemperatureUnit) -> String {
        let dash = "\u{2013}"
        switch segment {
        case .cpu:
            return snapshot.cpu?.busyFraction.map(percent) ?? dash
        case .memory:
            return snapshot.memory.map { memoryPercent(used: $0.usedBytes, total: $0.totalBytes) } ?? dash
        case .gpu:
            return snapshot.gpuBusyFraction.map(percent) ?? dash
        case .power:
            guard let watts = snapshot.power.flatMap(MetricsStore.chartWatts) else { return dash }
            return "\(Int(watts.rounded())) W"
        case .fans:
            return fanToken(snapshot.fans)
        case .temperature:
            return temperature(snapshot.temperatures?.map(\.celsius).max(), unit: unit)
        }
    }

    /// `CPU 12% · RAM 50%` for `.text`, `12%  50%` for `.icons` (the view draws the icons).
    /// `Gauge` when no segment is shown, so the menu bar item never disappears.
    public static func menuBar(
        _ snapshot: Snapshot,
        segments: [MenuBarSegment],
        style: MenuBarStyle,
        unit: TemperatureUnit
    ) -> String {
        guard !segments.isEmpty else { return "Gauge" }
        switch style {
        case .text:
            return segments
                .map { "\(menuBarName($0)) \(menuBarValue($0, snapshot, unit: unit))" }
                .joined(separator: " \u{00B7} ")
        case .icons:
            return segments.map { menuBarValue($0, snapshot, unit: unit) }.joined(separator: "  ")
        }
    }

    /// True when no sample has arrived, or the last one is older than three intervals.
    public static func isStale(lastUpdate: Date?, now: Date, interval: Int) -> Bool {
        guard let lastUpdate else { return true }
        return now.timeIntervalSince(lastUpdate) > Double(3 * max(interval, 1))
    }

    /// The span a full history covers, for example `Last 2 min` or `Last 30 s`.
    public static func historyWindow(samples: Int, interval: Int) -> String {
        let seconds = samples * interval
        if seconds >= 60, seconds % 60 == 0 { return "Last \(seconds / 60) min" }
        return "Last \(seconds) s"
    }

    /// Where the power goes: `Adapter 28 W → Mac 16 W → Battery +12 W` on the adapter,
    /// `Battery −8 W → Mac 8 W` on battery. Nil when neither source is known.
    /// On battery the Mac figure stands in for the battery's, which the gauge refreshes only once a minute.
    public static func powerFlow(_ power: PowerSample) -> String? {
        let arrow = " \u{2192} "
        let mac = power.systemWatts.map { "Mac \(wholeWatts($0))" }
        if let adapter = power.adapterWatts, adapter.rounded() > 0 {
            let battery = power.batteryWatts.map { "Battery \(signedWatts($0))" }
            return (["Adapter \(wholeWatts(adapter))", mac, battery].compactMap { $0 }).joined(separator: arrow)
        }
        if let battery = power.batteryWatts, battery < 0 {
            let drain = power.systemWatts.map { -$0 } ?? battery
            return (["Battery \(signedWatts(drain))", mac].compactMap { $0 }).joined(separator: arrow)
        }
        return nil
    }

    private static func wholeWatts(_ watts: Double) -> String {
        "\(Int(watts.rounded())) W"
    }

    /// `+12 W`, `−8 W` with a true minus sign, or `0 W`.
    private static func signedWatts(_ watts: Double) -> String {
        let whole = Int(watts.rounded())
        if whole > 0 { return "+\(whole) W" }
        if whole < 0 { return "\u{2212}\(-whole) W" }
        return "0 W"
    }

    public static func menuBar(_ snapshot: Snapshot) -> String {
        let cpu = snapshot.cpu?.busyFraction.map(percent) ?? "\u{2013}"
        let ram = snapshot.memory.map { memoryPercent(used: $0.usedBytes, total: $0.totalBytes) } ?? "\u{2013}"
        let gpu = snapshot.gpuBusyFraction.map(percent) ?? "\u{2013}"
        let dot = "\u{00B7}"
        return "CPU \(cpu) \(dot) RAM \(ram) \(dot) GPU \(gpu) \(dot) \(fanToken(snapshot.fans))"
    }
}
