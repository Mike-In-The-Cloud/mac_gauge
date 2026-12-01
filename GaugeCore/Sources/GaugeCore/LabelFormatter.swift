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

    public static func menuBar(_ snapshot: Snapshot) -> String {
        let cpu = snapshot.cpu?.busyFraction.map(percent) ?? "\u{2013}"
        let ram = snapshot.memory.map { gigabytes($0.usedBytes) } ?? "\u{2013}"
        let gpu = snapshot.gpuBusyFraction.map(percent) ?? "\u{2013}"
        let dot = "\u{00B7}"
        return "CPU \(cpu) \(dot) RAM \(ram) \(dot) GPU \(gpu) \(dot) \(fanToken(snapshot.fans))"
    }
}
