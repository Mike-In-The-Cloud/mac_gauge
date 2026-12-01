// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GaugeCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GaugeCore", targets: ["GaugeCore"]),
        .executable(name: "gauge-probe", targets: ["gauge-probe"]),
    ],
    targets: [
        .target(name: "SMCBridge", publicHeadersPath: "include"),
        .target(
            name: "IOReportBridge",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedLibrary("IOReport"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .target(name: "GaugeCore", dependencies: ["SMCBridge", "IOReportBridge"]),
        .executableTarget(name: "gauge-probe", dependencies: ["GaugeCore"]),
        .testTarget(name: "GaugeCoreTests", dependencies: ["GaugeCore"]),
    ]
)
