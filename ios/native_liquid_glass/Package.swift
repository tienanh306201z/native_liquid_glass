// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "native_liquid_glass",
    platforms: [
        .iOS("13.0"),
    ],
    products: [
        .library(name: "native-liquid-glass", targets: ["native_liquid_glass"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "native_liquid_glass",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),
            ]
        )
    ]
)
