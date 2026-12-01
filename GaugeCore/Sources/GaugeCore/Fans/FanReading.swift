public struct FanReading: Sendable, Equatable {
    public var index: Int
    public var actualRPM: Double
    public var minimumRPM: Double?
    public var maximumRPM: Double?
    public var targetRPM: Double?

    public init(
        index: Int,
        actualRPM: Double,
        minimumRPM: Double? = nil,
        maximumRPM: Double? = nil,
        targetRPM: Double? = nil
    ) {
        self.index = index
        self.actualRPM = actualRPM
        self.minimumRPM = minimumRPM
        self.maximumRPM = maximumRPM
        self.targetRPM = targetRPM
    }
}
