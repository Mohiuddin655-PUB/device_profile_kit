// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "device_profile_kit",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "device-profile-kit", targets: ["device_profile_kit"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "device_profile_kit",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                // The disk-space reading is a required-reason API, declared in the privacy manifest.
                .process("PrivacyInfo.xcprivacy")
            ],
            linkerSettings: [
                // The cellular generation, for the network quality estimate; it needs no permission.
                .linkedFramework("CoreTelephony")
            ]
        )
    ]
)
