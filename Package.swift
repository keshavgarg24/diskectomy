// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Diskectomy",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "DiskectomyCore", targets: ["DiskectomyCore"]),
        .executable(name: "Diskectomy", targets: ["Diskectomy"]),
        .executable(name: "diskectomy-cli", targets: ["DiskectomyCLI"]),
    ],
    targets: [
        .target(name: "DiskectomyCore", path: "Sources/DiskectomyCore"),
        .executableTarget(name: "Diskectomy", dependencies: ["DiskectomyCore"], path: "Sources/Diskectomy",
                          linkerSettings: [.unsafeFlags(["-weak_framework", "FoundationModels"])]),
        // The `diskectomy` command. It lives inside the app and is named diskectomy-cli here because a file called
        // diskectomy would collide with the app's Diskectomy on the Mac's case-insensitive file system.
        .executableTarget(name: "DiskectomyCLI", dependencies: ["DiskectomyCore"], path: "Sources/DiskectomyCLI",
                          linkerSettings: [.unsafeFlags(["-weak_framework", "FoundationModels"])]),
        // XCTest needs full Xcode; this runner works with the Command Line Tools alone.
        .executableTarget(name: "DiskectomyChecks", dependencies: ["DiskectomyCore"], path: "Sources/DiskectomyChecks"),
    ]
)
