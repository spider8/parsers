// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Parsers",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "ParsersCore"),
        .executableTarget(name: "Parsers", dependencies: ["ParsersCore"]),
        .testTarget(name: "ParsersCoreTests", dependencies: ["ParsersCore"]),
    ]
)
