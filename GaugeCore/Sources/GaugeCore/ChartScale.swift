/// Y-axis tops for history charts, so low readings still show a visible line.
public enum ChartScale {
    /// The smallest step that leaves 20% headroom above the largest value, capped at the last step.
    public static func upperBound(for values: [Double], steps: [Double] = [0.2, 0.5, 1]) -> Double {
        guard let last = steps.last else { return 1 }
        let peak = (values.max() ?? 0) * 1.2
        return steps.first { $0 >= peak } ?? last
    }
}
