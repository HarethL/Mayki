// Copyright (c) 2026 Harith Alammash
// Bench apple|nano|full <locale> <file>...   prints: file, seconds taken, text
import AVFoundation
import Engine
import Foundation
import Words

let args = CommandLine.arguments
func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

func apple(_ url: URL) async throws -> String {
    let e = Engine(locale: Locale(identifier: args[2])); try await e.prepare()
    let pieces = e.pieces(); var text = ""
    try await e.start(); try e.feed(file: url)
    async let done: Void = e.finish()
    for try await p in pieces where p.final { text += p.text + " " }
    try await done
    return text
}
func strong(_ s: Strong, _ url: URL) async throws -> String {
    let sound = Sound(); var cut = Segmenter(), parts: [[Float]] = [], text = ""
    try Sound.read(url) { parts += cut.add(sound.samples($0)) }
    if let last = cut.finish() { parts.append(last) }
    for p in parts { text += await s.text(p, language: String(args[2].prefix(2))) + " " }
    return text
}

var model: Strong?
if let size = Strong.Size(rawValue: args[1]) {
    let a = Date(); if !Strong.isHere(size) { try await Strong.download(size) { _ in } }
    let b = Date(); model = try await Strong.load(size); note("download \(b.timeIntervalSince(a)) s, load \(Date().timeIntervalSince(b)) s")
}
for path in args.dropFirst(3) {
    let began = Date(), url = URL(fileURLWithPath: path)
    do {
        let text = model == nil ? try await apple(url) : try await strong(model!, url)
        print("\(path)\t\(Date().timeIntervalSince(began))\t\(text.replacingOccurrences(of: "\n", with: " "))")
    } catch { print("\(path)\t-1\tERROR \(error)") }
}
