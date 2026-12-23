// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ArmoryCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ArmoryCore",
            targets: ["ArmoryCore"]
        )
    ],
    targets: [
        .target(
            name: "ArmoryCore",
            path: "Sources/ArmoryCore"
        ),
        .testTarget(
            name: "ArmoryCoreTests",
            dependencies: ["ArmoryCore"],
            path: "Tests/ArmoryCoreTests"
        )
    ]
)
