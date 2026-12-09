// swift-tools-version:5.9
import PackageDescription

// Everything that is not a screen lives here so it can be tested without Xcode.
let package = Package(
    name: "WorkoutCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "WorkoutCore", targets: ["WorkoutCore"])
    ],
    targets: [
        .target(name: "WorkoutCore"),
        .testTarget(name: "WorkoutCoreTests", dependencies: ["WorkoutCore"])
    ]
)
