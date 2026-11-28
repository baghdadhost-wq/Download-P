// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DownloadPClient",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [
        .library(name: "DownloadPClient", targets: ["DownloadPClient"]),
        .library(name: "DownloadPCore", targets: ["DownloadPCore"])
    ],
    targets: [
        .target(name: "DownloadPClient", path: "Integration"),
        .target(name: "DownloadPCore", path: "Core"),
        .testTarget(name: "DownloadPTests", dependencies: ["DownloadPClient", "DownloadPCore"], path: "PackageTests", resources: [.copy("Fixtures")])
    ]
)
