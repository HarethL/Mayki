// swift-tools-version:5.9
// Copyright (c) 2026 Harith Alammash
import PackageDescription

var targets: [Target] = [
    .target(name: "MaykiCore"),                              // pure logic, also builds on Linux
    .executableTarget(name: "Checks", dependencies: ["MaykiCore"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Mayki", dependencies: ["MaykiCore"]))
#endif

let package = Package(name: "Mayki", platforms: [.macOS(.v14)], targets: targets)
