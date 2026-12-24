// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentPulse",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AgentPulseCore", targets: ["AgentPulseCore"]),
        .executable(name: "AgentPulse", targets: ["AgentPulseApp"]),
    ],
    targets: [
        .target(
            name: "AgentPulseCore",
            path: "Sources/AgentPulseCore"
        ),
        .executableTarget(
            name: "AgentPulseApp",
            dependencies: ["AgentPulseCore"],
            path: "Sources/AgentPulseApp"
        ),
        .testTarget(
            name: "AgentPulseCoreTests",
            dependencies: ["AgentPulseCore"],
            path: "Tests/AgentPulseCoreTests"
        ),
    ]
)
