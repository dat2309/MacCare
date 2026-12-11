// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacCare",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "MacCare", targets: ["MacCare"]),
        .executable(name: "MacCareBenchmark", targets: ["MacCareBenchmark"])
    ],
    targets: [
        .target(name: "MacCareCore"),
        .executableTarget(name: "MacCare", dependencies: ["MacCareCore"]),
        .executableTarget(name: "MacCareBenchmark", dependencies: ["MacCareCore"]),
        .testTarget(name: "MacCareCoreTests", dependencies: ["MacCareCore"])
    ]
)
