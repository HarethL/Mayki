// swift-tools-version:5.9
// Copyright (c) 2026 Harith Alammash
import PackageDescription

let package = Package(name: "MaykiTranscript", platforms: [.macOS("26.0")], targets: [
    .target(name: "Engine"),
    .executableTarget(name: "Bench", dependencies: ["Engine"]),
    .executableTarget(name: "MaykiTranscript", dependencies: ["Engine"]),
])
