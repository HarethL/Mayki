// swift-tools-version:5.10
// Copyright (c) 2026 Harith Alammash
import PackageDescription

let package = Package(name: "MaykiTranscript", platforms: [.macOS("26.0")], dependencies: [
    // Runs Cohere Transcribe 2 on the Mac's own chip. Apache 2.0.
    .package(url: "https://github.com/soniqo/speech-swift", revision: "e2fbb6d3de66ab5cb60440608ce1567e12778e87"),
], targets: [
    .target(name: "Words"),                                   // pure logic
    .executableTarget(name: "Checks", dependencies: ["Words"]),
    .target(name: "Engine", dependencies: [
        "Words",
        .product(name: "CohereTranscribeASR", package: "speech-swift"),
        .product(name: "AudioCommon", package: "speech-swift"),
    ]),
    .executableTarget(name: "Bench", dependencies: ["Engine"]),
    .executableTarget(name: "MaykiTranscript", dependencies: ["Engine", "Words"]),
])
