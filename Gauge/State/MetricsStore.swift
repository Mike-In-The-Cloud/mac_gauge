import Foundation
import Observation

/// Latest snapshot for the menu bar. Sampler wiring comes later; scaffold shows dashes.
@MainActor
@Observable
final class MetricsStore {
    var label: String = "CPU – · RAM – · GPU – · – rpm"
}
