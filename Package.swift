// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LumaSync",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LumaSync", targets: ["LumaSync"])
    ],
    targets: [
        .executableTarget(
            name: "LumaSync",
            path: "Sources/LumaSync",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Accelerate"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Carbon")
            ]
        ),
        .testTarget(
            name: "LumaSyncTests",
            dependencies: ["LumaSync"],
            path: "Tests/LumaSyncTests"
        )
    ]
)
