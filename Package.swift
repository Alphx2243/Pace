// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "PaceDomain",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "PaceDomain", targets: ["PaceDomain"])],
    targets: [
        .target(name: "PaceDomain", path: "Pace", sources: ["Models/FinanceModels.swift", "Domain/FinanceEngine.swift", "Persistence/FinanceRepository.swift"]),
        .testTarget(name: "PaceDomainTests", dependencies: ["PaceDomain"], path: "PaceTests")
    ]
)
