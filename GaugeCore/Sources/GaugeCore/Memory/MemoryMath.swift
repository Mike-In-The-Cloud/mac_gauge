public struct MemoryPageCounts: Equatable, Sendable {
    public var internalPages: UInt64
    public var purgeablePages: UInt64
    public var wiredPages: UInt64
    public var compressedPages: UInt64

    public init(
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressedPages: UInt64
    ) {
        self.internalPages = internalPages
        self.purgeablePages = purgeablePages
        self.wiredPages = wiredPages
        self.compressedPages = compressedPages
    }
}

public enum MemoryMath {
    /// App pages saturate at 0, then wired and compressed are added, then scaled by the page size.
    public static func usedBytes(_ counts: MemoryPageCounts, pageSize: UInt64) -> UInt64 {
        let appPages = counts.internalPages >= counts.purgeablePages
            ? counts.internalPages - counts.purgeablePages
            : 0
        return (appPages + counts.wiredPages + counts.compressedPages) * pageSize
    }

    public static func compressedBytes(_ counts: MemoryPageCounts, pageSize: UInt64) -> UInt64 {
        counts.compressedPages * pageSize
    }
}
