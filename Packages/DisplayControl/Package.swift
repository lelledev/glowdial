// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DisplayControl",
    platforms: [.macOS("27.3")],
    products: [
        // Uses only public APIs. Glowdial Lite contains nothing else.
        .library(name: "DisplayControl", targets: ["DisplayControl"]),
        // Changes the backlight with functions that Apple doesn't document. Only for Glowdial.
        .library(name: "HardwareControl", targets: ["HardwareControl"]),
    ],
    targets: [
        .target(name: "DisplayControl"),
        .target(name: "HardwareControl", dependencies: ["DisplayControl"]),
        .testTarget(name: "DisplayControlTests", dependencies: ["DisplayControl"]),
        .testTarget(name: "HardwareControlTests", dependencies: ["HardwareControl", "DisplayControl"]),
    ],
    swiftLanguageModes: [.v6]
)
