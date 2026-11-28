// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DownloadPClient",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "DownloadPClient", targets: ["DownloadPClient"])],
    targets: [.target(name: "DownloadPClient", path: "Integration")]
)
