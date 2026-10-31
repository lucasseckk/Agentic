// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Agentic",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Agentic", targets: ["Agentic"]),
        .library(name: "AgenticCore", targets: ["AgenticCore"]),
    ],
    targets: [
        .target(name: "AgenticCore"),
        .executableTarget(name: "Agentic", dependencies: ["AgenticCore"]),
        .testTarget(name: "AgenticCoreTests", dependencies: ["AgenticCore"]),
    ]
)
