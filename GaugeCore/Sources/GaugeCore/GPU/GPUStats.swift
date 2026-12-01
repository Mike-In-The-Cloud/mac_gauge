import Foundation

public enum GPUStats {
    public static func utilization(from stats: [String: Any]) throws -> Double {
        guard let published = stats["Device Utilization %"] as? NSNumber else {
            throw ReaderError.notFound("Device Utilization %")
        }
        return published.doubleValue / 100
    }

    public static func maxUtilization(_ values: [Double]) -> Double {
        guard let largest = values.max() else {
            return 0
        }
        return largest
    }
}
