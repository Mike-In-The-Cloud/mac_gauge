import Foundation

public final class ThermalReader: ThermalReadingSource {
    public init() {}

    public func read() throws -> ThermalLevel {
        Self.level(ProcessInfo.processInfo.thermalState)
    }

    public static func level(_ state: ProcessInfo.ThermalState) -> ThermalLevel {
        switch state {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .nominal
        }
    }
}
