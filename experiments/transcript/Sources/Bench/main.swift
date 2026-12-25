// Copyright (c) 2026 Harith Alammash
// Bench <locale> <file>...   prints: file, seconds taken, text
import AVFoundation
import Engine
import Foundation

let args = CommandLine.arguments
for path in args.dropFirst(2) {
    let e = Engine(locale: Locale(identifier: args[1]))
    do {
        try await e.prepare()
        let began = Date(); var first: Double?, text = ""
        let pieces = e.pieces()
        try await e.start(); try e.feed(file: URL(fileURLWithPath: path))
        async let done: Void = e.finish()
        for try await p in pieces { if first == nil { first = Date().timeIntervalSince(began) }; if p.final { text += p.text + " " } }
        try await done
        print("\(path)\t\(Date().timeIntervalSince(began))\t\(text.replacingOccurrences(of: "\n", with: " "))")
    } catch { print("\(path)\t-1\tERROR \(error)") }
}
