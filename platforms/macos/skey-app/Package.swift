// swift-tools-version: 5.9
import Foundation
import PackageDescription

let packageDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let bridgingHeader = packageDirectory.appendingPathComponent("Support/BridgingHeader.h").path
let coreLibraryDirectory = packageDirectory
    .appendingPathComponent("../../../core/target/release")
    .standardizedFileURL.path

let package = Package(
    name: "SKey",
    defaultLocalization: "vi",
    platforms: [
        // Keep this compatible with the declared Swift tools version (5.9).
        // macOS 14 is also the deployment target used by the application build.
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SKey", targets: ["SKey"])
    ],
    targets: [
        .systemLibrary(name: "CSKey", path: "Sources/CSKey/include"),
        .executableTarget(
            name: "SKey",
            dependencies: ["CSKey"],
            path: "Sources",
            exclude: [
                "CSKey"
            ],
            resources: [
                .process("../Resources")
            ],
            swiftSettings: [
                .unsafeFlags([
                    "-import-objc-header", bridgingHeader
                ])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L", coreLibraryDirectory,
                    "-lskey",
                    "-Xlinker", "-weak_framework", "-Xlinker", "Translation"
                ]),
                .linkedFramework("Cocoa"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CryptoKit"),
                .linkedFramework("Vision"),
                .linkedFramework("NaturalLanguage"),
                .linkedFramework("ImageIO"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "SKeyTests",
            dependencies: ["SKey"],
            path: "Tests/Unit"
        )
    ]
)
