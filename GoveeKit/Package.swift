// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "GoveeKit",
    platforms: [.macOS(.v15)],
    products: [.library(name: "GoveeKit", targets: ["GoveeKit"])],
    targets: [
        .target(name: "GoveeKit"),
        .testTarget(name: "GoveeKitTests", dependencies: ["GoveeKit"], resources: [.copy("Fixtures")]),
    ]
)
