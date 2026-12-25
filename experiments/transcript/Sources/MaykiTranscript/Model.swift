// Copyright (c) 2026 Harith Alammash
import AppKit
import AVFoundation
import Engine
import SwiftUI

let arabicUI = Locale.preferredLanguages.first?.hasPrefix("ar") ?? false
func L(_ ar: String, _ en: String) -> String { arabicUI ? ar : en }
let tracing = CommandLine.arguments.contains("--trace")
func trace(_ s: String) { if tracing { print(s); fflush(stdout) } }

struct Line: Identifiable { let id: Int; let text: String; var translated: String? }

@MainActor final class Model: ObservableObject {
    enum State: Equatable { case idle, preparing, listening, reading, finishing }

    @Published var state = State.idle
    @Published var lines: [Line] = []
    @Published var partial = ""
    @Published var problem: String?
    @Published var languages: [Locale] = []
    @Published var speech = UserDefaults.standard.string(forKey: "speech") ?? "ar-SA" { didSet { UserDefaults.standard.set(speech, forKey: "speech") } }
    @Published var translate = UserDefaults.standard.bool(forKey: "translate") { didSet { UserDefaults.standard.set(translate, forKey: "translate") } }
    @Published var saved = true

    private var engine: Engine?
    private var mic: AVAudioEngine?
    private var work: Task<Void, Never>?
    private var micChange: NSObjectProtocol?

    var busy: Bool { state != .idle }
    var source: Locale.Language { Locale(identifier: speech).language }
    var target: Locale.Language { Locale.Language(identifier: speech.hasPrefix("ar") ? "en" : "ar") }

    func loadLanguages() async {
        languages = await Engine.locales().sorted { name($0) < name($1) }
        trace("languages \(languages.count)")
    }
    func name(_ l: Locale) -> String { Locale.current.localizedString(forIdentifier: l.identifier) ?? l.identifier }

    func toggle() { state == .listening ? stop() : begin(nil) }
    func open(_ file: URL) { if !busy { begin(file) } }

    private func begin(_ file: URL?) {
        guard !busy else { return }
        problem = nil; state = .preparing
        work = Task {
            let e = Engine(locale: Locale(identifier: speech)); engine = e
            do {
                if file == nil, !(await AVCaptureDevice.requestAccess(for: .audio)) { throw Refused() }
                try await e.prepare(); try Task.checkCancellation()
                let pieces = e.pieces(); try await e.start()
                if let file {
                    state = .reading
                    let feeding = Task.detached { try e.feed(file: file); try await e.finish() }
                    try await collect(pieces); try await feeding.value
                } else {
                    try listen(e); state = .listening
                    try await collect(pieces)
                }
            } catch is CancellationError {} catch {
                trace("error \(error)"); problem = explain(error); await e.cancel()
            }
            silence(); partial = ""; engine = nil; state = .idle; trace("idle")
        }
    }

    private func collect(_ pieces: AsyncThrowingStream<Engine.Piece, Error>) async throws {
        for try await p in pieces {
            let t = p.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if p.final { partial = ""; if !t.isEmpty { lines.append(Line(id: lines.count, text: t)); saved = false; trace("final \(t)") } }
            else { partial = t; trace("partial \(t)") }
        }
    }

    private func listen(_ e: Engine) throws {
        let a = AVAudioEngine(); let node = a.inputNode, f = node.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0 else { throw NoMic() }
        node.installTap(onBus: 0, bufferSize: 4096, format: f, block: Model.tap(e))
        a.prepare(); try a.start(); mic = a
        // Another mic was plugged in or chosen: macOS stops the engine, so take the new one.
        micChange = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: a, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.state == .listening else { return }
                self.silence()
                do { try self.listen(e) } catch { self.problem = self.explain(error); self.stop() }
            }
        }
    }
    private nonisolated static func tap(_ e: Engine) -> AVAudioNodeTapBlock { { buffer, _ in try? e.feed(buffer) } }

    private func silence() {
        if let micChange { NotificationCenter.default.removeObserver(micChange) }; micChange = nil
        mic?.inputNode.removeTap(onBus: 0); mic?.stop(); mic = nil
    }

    func stop() {
        guard state == .listening, let engine else { return }
        silence(); state = .finishing
        Task { do { try await engine.finish() } catch { await engine.cancel() } }
    }
    func cancelReading() { guard state == .reading || state == .preparing else { return }; work?.cancel(); if let engine { Task { await engine.cancel() } } }

    // MARK: text
    var text: String { lines.map { l in l.text + (translate && l.translated != nil ? "\n" + l.translated! : "") }.joined(separator: "\n") }
    func clear() { lines = []; partial = ""; saved = true }
    func copy() { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
    @discardableResult func save() -> Bool {
        let p = NSSavePanel(); p.allowedContentTypes = [.plainText]
        let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = "yyyy-MM-dd HH.mm"
        p.nameFieldStringValue = "Mayki \(d.string(from: Date())).txt"
        guard p.runModal() == .OK, let u = p.url else { return false }
        do { try text.write(to: u, atomically: true, encoding: .utf8); saved = true; return true } catch { problem = error.localizedDescription; return false }
    }
    func setTranslation(_ id: Int, _ t: String) { if lines.indices.contains(id) { lines[id].translated = t; trace("translated \(t)") } }

    struct Refused: Error {}
    struct NoMic: Error {}
    private func explain(_ e: Error) -> String {
        switch e {
        case is Refused: return L("المايك غير مسموح لهذا التطبيق. اسمح به من إعدادات النظام، الخصوصية والأمن، الميكروفون.", "This app may not use the mic. Allow it in System Settings, Privacy & Security, Microphone.")
        case is NoMic: return L("لا يوجد مايك.", "There is no mic.")
        case EngineError.notSupported: return L("هذا الماك لا يفرّغ هذه اللغة على الجهاز.", "This Mac can't transcribe this language on the device.")
        default: return L("تعذّر التفريغ: ", "Could not transcribe: ") + e.localizedDescription
        }
    }
}
