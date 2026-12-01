import GaugeCore
import SwiftUI

struct ThermalBadge: View {
    let level: ThermalLevel?

    var body: some View {
        Text("Thermal: \(label)")
            .font(.caption.weight(.medium))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
    }

    private var label: String {
        level.map { $0.rawValue.capitalized } ?? "\u{2013}"
    }

    private var color: Color {
        switch level {
        case .fair: .yellow
        case .serious: .orange
        case .critical: .red
        case .nominal, nil: .secondary
        }
    }
}
