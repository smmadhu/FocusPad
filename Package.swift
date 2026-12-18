// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FocusPad",
    platforms: [.macOS(.v15)],
    targets: [
        // Rules and data logic with no SwiftUI or AppKit UI, so tests run without the app.
        .target(name: "FocusPadKit"),
        .executableTarget(
            name: "FocusPad",
            dependencies: ["FocusPadKit"],
            // App code runs on the main thread unless you say otherwise.
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "FocusPadKitTests", dependencies: ["FocusPadKit"]),
    ]
)
