// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Diskectomy",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "DiskectomyCore", path: "Sources/DiskectomyCore"),
        .executableTarget(name: "Diskectomy", dependencies: ["DiskectomyCore"], path: "Sources/Diskectomy"),
        // XCTest needs full Xcode; this runner works with the Command Line Tools alone.
        .executableTarget(name: "DiskectomyChecks", dependencies: ["DiskectomyCore"], path: "Sources/DiskectomyChecks"),
    ]
)
