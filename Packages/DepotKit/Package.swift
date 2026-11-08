// swift-tools-version: 6.2
import PackageDescription

// Everything of the Depot-App that isn't UIKit or WebKit glue, so `swift test` runs it on macOS.
let package = Package(
    name: "DepotKit",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "DepotKit", targets: ["DepotKit"])],
    targets: [
        .target(name: "DepotKit"),
        .testTarget(name: "DepotKitTests", dependencies: ["DepotKit"]),
    ]
)
