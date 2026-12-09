// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Parsers",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ParsersCore"),
        .executableTarget(name: "Parsers", dependencies: ["ParsersCore"]),
        .testTarget(name: "ParsersCoreTests", dependencies: ["ParsersCore"]),
    ]
)
