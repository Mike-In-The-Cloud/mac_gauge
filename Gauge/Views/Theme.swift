import SwiftUI

enum Theme {
    static let cpu = Color.blue
    static let memory = Color.green
    static let gpu = Color.purple
    static let power = Color.yellow
    static let fans = Color.teal

    /// Orange from 85 °C, red from 95 °C, otherwise the normal text color.
    static func warning(celsius: Double?) -> Color {
        guard let celsius else { return .secondary }
        if celsius >= 95 { return .red }
        if celsius >= 85 { return .orange }
        return .primary
    }
}
