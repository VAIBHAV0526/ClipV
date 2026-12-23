// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ClipV",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ClipV", targets: ["ClipV"])
    ],
    targets: [
        .target(
            name: "ClipVCore",
            path: "Sources/ClipVCore"
        ),
        .executableTarget(
            name: "ClipV",
            dependencies: ["ClipVCore"],
            path: "Sources/ClipV",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "ClipVTests",
            dependencies: ["ClipVCore"],
            path: "Tests/ClipVTests"
        )
    ]
)
