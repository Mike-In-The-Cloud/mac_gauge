import GaugeCore

extension MenuBarSegment {
    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memory"
        case .gpu: "GPU"
        case .power: "Power"
        case .fans: "Fans"
        case .temperature: "Temperature"
        }
    }

    /// `display` for the GPU, because `cpu.fill` next to `cpu` reads as a second CPU.
    var symbol: String {
        switch self {
        case .cpu: "cpu"
        case .memory: "memorychip"
        case .gpu: "display"
        case .power: "bolt.fill"
        case .fans: "fan"
        case .temperature: "thermometer.medium"
        }
    }
}

extension MenuBarStyle {
    var title: String {
        switch self {
        case .icons: "Icons"
        case .text: "Text"
        }
    }
}

extension TemperatureUnit {
    var title: String {
        switch self {
        case .celsius: "Celsius"
        case .fahrenheit: "Fahrenheit"
        }
    }
}
