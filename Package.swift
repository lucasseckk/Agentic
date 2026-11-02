// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Agentic",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Agentic", targets: ["Agentic"]),
        .executable(name: "agentic-bridge", targets: ["AgenticBridge"]),
        .library(name: "AgenticCore", targets: ["AgenticCore"]),
    ],
    targets: [
        .target(name: "AgenticCore"),
        .executableTarget(name: "Agentic", dependencies: ["AgenticCore"]),
        .executableTarget(name: "AgenticBridge", dependencies: ["AgenticCore"]),
        .testTarget(
            name: "AgenticCoreTests",
            dependencies: ["AgenticCore"],
            resources: [.process("Fixtures")]
        ),
    ]
)
