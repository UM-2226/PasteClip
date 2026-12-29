// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PasteClip",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "PasteClip", targets: ["PasteClip"])
    ],
    targets: [
        .executableTarget(
            name: "PasteClip",
            path: "Sources/PasteClip",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("AVFoundation")
            ]
        ),
        .testTarget(
            name: "PasteClipTests",
            dependencies: ["PasteClip"],
            path: "Tests/PasteClipTests"
        )
    ]
)
