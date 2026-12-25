// Copyright (c) 2026 Harith Alammash
import AppKit
import AVFoundation
import Engine
import SwiftUI
import Words

let arabicUI = Locale.preferredLanguages.first?.hasPrefix("ar") ?? false
func L(_ ar: String, _ en: String) -> String { arabicUI ? ar : en }
let tracing = CommandLine.arguments.contains("--trace")
func trace(_ s: String) { if tracing { print(s); fflush(stdout) } }

struct Line: Identifiable { let id: Int; var text: String; var translated: String? }

@MainActor final class Model: ObservableObject {
    enum State: Equatable { case idle, preparing, listening, reading, finishing }
    enum Better: Equatable { case absent, downloading(Double), loading, ready }

    @Published var state = State.idle
    @Published var lines: [Line] = []
    /// Heard but not settled yet: the sentences on their way through the stronger engine, and the words being said.
    @Published var waiting: [String] = []
    @Published var partial = ""
    @Published var problem: String?
    @Published var languages: [Locale] = []
    @Published var speech = UserDefaults.standard.string(forKey: "speech") ?? "ar-SA" { didSet { UserDefaults.standard.set(speech, forKey: "speech") } }
    @Published var translate = UserDefaults.standard.bool(forKey: "translate") { didSet { UserDefaults.standard.set(translate, forKey: "translate") } }
    @Published var saved = true
    @Published var better = Better.absent
    @Published var memory = Memory() { didSet { UserDefaults.standard.set(try? JSONEncoder().encode(memory), forKey: "memory") } }
    @Published var justLearned: Memory.Rule?

    private var strong: Strong?
    private var engine: Engine?
    private var mic: AVAudioEngine?
    private var work: Task<Void, Never>?
    private var micChange: NSObjectProtocol?
    private var partialChanged = Date()
    private var skipPartials = false
    private var sentences: AsyncStream<[Float]>.Continuation?

    static let size = Strong.Size(rawValue: UserDefaults.standard.string(forKey: "model") ?? "") ?? .nano

    init() {
        if let d = UserDefaults.standard.data(forKey: "memory"), let m = try? JSONDecoder().decode(Memory.self, from: d) { memory = m }
        if Strong.isHere(Model.size) { loadBetter() }
    }

    var busy: Bool { state != .idle }
    var source: Locale.Language { Locale(identifier: speech).language }
    var target: Locale.Language { Locale.Language(identifier: speech.hasPrefix("ar") ? "en" : "ar") }
    private var code: String { String(speech.prefix(2)) }
    private var strongNow: Strong? { Strong.languages.contains(code) ? strong : nil }

    func loadLanguages() async {
        languages = await Engine.locales().sorted { name($0) < name($1) }
        trace("languages \(languages.count)")
    }
    func name(_ l: Locale) -> String { Locale.current.localizedString(forIdentifier: l.identifier) ?? l.identifier }

    // MARK: the stronger engine
    func getBetter() {
        guard better == .absent else { return }
        better = .downloading(0); problem = nil
        Task {
            do {
                try await Strong.download(Model.size) { p in Task { @MainActor in if case .downloading = self.better { self.better = .downloading(p) } } }
                loadBetter()
            } catch { trace("error \(error)"); better = .absent; problem = L("لم يكتمل التنزيل: ", "The download did not finish: ") + error.localizedDescription }
        }
    }
    private func loadBetter() {
        better = .loading
        Task {
            do {
                let s = try await Strong.load(Model.size)
                _ = await s.text([Float](repeating: 0, count: 16000), language: "ar")     // the first run is slow, so get it over with
                strong = s; better = .ready; trace("better ready")
            } catch { trace("error \(error)"); better = .absent; problem = L("تعذّر تشغيل المحرك الأدق: ", "The better engine did not start: ") + error.localizedDescription }
        }
    }

    // MARK: listening
    func toggle() { state == .listening ? stop() : begin(nil) }
    func open(_ file: URL) { if !busy { begin(file) } }

    private func begin(_ file: URL?) {
        guard !busy else { return }
        problem = nil; state = .preparing
        work = Task {
            do {
                while better == .loading { try await Task.sleep(for: .milliseconds(100)) }      // a second or two after the app opens
                if let file { try await read(file) } else { try await live() }
            } catch is CancellationError {} catch {
                trace("error \(error)"); problem = explain(error); await engine?.cancel()
            }
            silence(); sentences?.finish(); sentences = nil
            partial = ""; waiting = []; skipPartials = false; engine = nil; state = .idle; trace("idle")
        }
    }

    private func ready() async throws -> (Engine, AsyncThrowingStream<Engine.Piece, Error>) {
        let e = Engine(locale: Locale(identifier: speech), hints: memory.hints); engine = e
        try await e.prepare(); try Task.checkCancellation()
        let pieces = e.pieces(); try await e.start()
        return (e, pieces)
    }

    private func read(_ file: URL) async throws {
        guard let strong = strongNow else {
            let (e, pieces) = try await ready(); state = .reading
            let feeding = Task.detached { try e.feed(file: file); try await e.finish() }
            try await collect(pieces, keep: true); try await feeding.value; return
        }
        state = .reading
        let (stream, out) = AsyncStream.makeStream(of: [Float].self)
        let cutting = Task.detached {
            defer { out.finish() }
            let sound = Sound(); var cut = Segmenter()
            try Sound.read(file) { b in for s in cut.add(sound.samples(b)) { out.yield(s) } }
            if let last = cut.finish() { out.yield(last) }
        }
        for await s in stream {
            let t = await strong.text(s, language: code)
            if Task.isCancelled { cutting.cancel(); throw CancellationError() }
            add(t)
        }
        try await cutting.value
    }

    /// Apple's engine shows the words while they are said. At each pause the stronger engine, if it is here, writes the sentence.
    /// Apple's sometimes gives up in the middle: then a new one takes over and the text stays.
    private func live() async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Refused() }
        let strong = strongNow
        var writing: Task<Void, Never>?
        if let strong {
            let (stream, out) = AsyncStream.makeStream(of: [Float].self); sentences = out
            writing = Task {
                for await s in stream {
                    let t = await strong.text(s, language: code)
                    if !waiting.isEmpty { waiting.removeFirst() }
                    add(t)
                }
            }
        }
        var early = 0
        while true {
            let (e, pieces) = try await ready(), began = Date()
            try listen(e, cut: strong != nil); state = .listening
            let pauses = Task { if strong == nil { await settleAtPauses(e) } }
            defer { pauses.cancel() }
            do {
                try await collect(pieces, keep: strong == nil)
                sentences?.finish(); sentences = nil; await writing?.value; return
            } catch {
                early = Date().timeIntervalSince(began) < 5 ? early + 1 : 0
                guard state == .listening, early < 3 else { throw error }
                trace("again after \(error)"); silence(); await e.cancel()
                if strong == nil { add(partial) }
                partial = ""; skipPartials = false
            }
        }
    }

    /// The stronger engine takes over what was just said.
    private func sentenceEnded(_ s: [Float]) {
        guard let sentences else { return }
        waiting.append(partial); if !partial.isEmpty { skipPartials = true }
        partial = ""; sentences.yield(s); trace("sentence \(Double(s.count) / 16000) s")
        if let engine { Task { try? await engine.settle() } }
    }

    private func settleAtPauses(_ e: Engine) async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(300))
            if state == .listening, !partial.isEmpty, Date().timeIntervalSince(partialChanged) > 1.5 { partialChanged = Date(); try? await e.settle() }
        }
    }

    private func add(_ raw: String) {
        let t = memory.apply(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !t.isEmpty else { return }
        lines.append(Line(id: (lines.last?.id ?? -1) + 1, text: t)); saved = false; trace("final \(t)")
    }

    private func collect(_ pieces: AsyncThrowingStream<Engine.Piece, Error>, keep: Bool) async throws {
        for try await p in pieces {
            let t = p.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if p.final { skipPartials = false; partial = ""; if keep { add(t) } }
            else if !skipPartials, t != partial { partial = t; partialChanged = Date(); trace("partial \(t)") }
        }
    }

    /// Lives on the audio thread.
    private final class Cutter: @unchecked Sendable {
        let sound = Sound(); var cut = Segmenter(); let lock = NSLock()
        func add(_ b: AVAudioPCMBuffer) -> [[Float]] { lock.withLock { cut.add(sound.samples(b)) } }
        func finish() -> [Float]? { lock.withLock { cut.finish() } }
    }
    private var cutter: Cutter?

    private func listen(_ e: Engine, cut: Bool) throws {
        let a = AVAudioEngine(); let node = a.inputNode, f = node.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0 else { throw NoMic() }
        let c = cut ? Cutter() : nil; cutter = c
        node.installTap(onBus: 0, bufferSize: 4096, format: f, block: Model.tap(e, c) { s in Task { @MainActor [weak self] in self?.sentenceEnded(s) } })
        a.prepare(); try a.start(); mic = a
        // Another mic was plugged in or chosen: macOS stops the engine, so take the new one.
        micChange = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: a, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.state == .listening else { return }
                self.silence()
                do { try self.listen(e, cut: cut) } catch { self.problem = self.explain(error); self.stop() }
            }
        }
    }
    private nonisolated static func tap(_ e: Engine, _ c: Cutter?, _ ended: @escaping @Sendable ([Float]) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            try? e.feed(buffer)
            if let c { for s in c.add(buffer) { ended(s) } }
        }
    }

    private func silence() {
        if let micChange { NotificationCenter.default.removeObserver(micChange) }; micChange = nil
        mic?.inputNode.removeTap(onBus: 0); mic?.stop(); mic = nil
        if let last = cutter?.finish() { sentenceEnded(last) }
        cutter = nil
    }

    func stop() {
        guard state == .listening, let engine else { return }
        state = .finishing; silence()
        Task { do { try await engine.finish() } catch { await engine.cancel() } }
    }
    func cancelReading() { guard state == .reading || state == .preparing else { return }; work?.cancel(); if let engine { Task { await engine.cancel() } } }

    // MARK: text
    var text: String { lines.map { l in l.text + (translate && l.translated != nil ? "\n" + l.translated! : "") }.joined(separator: "\n") }
    func clear() { lines = []; saved = true; justLearned = nil }
    /// Takes in a correction that is still being typed.
    static func takeInTyping() { NSApp.windows.forEach { if $0.firstResponder is EditableLine.Field { $0.makeFirstResponder(nil) } } }
    func copy() { Model.takeInTyping(); NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
    @discardableResult func save() -> Bool {
        Model.takeInTyping()
        let p = NSSavePanel(); p.allowedContentTypes = [.plainText]
        let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = "yyyy-MM-dd HH.mm"
        p.nameFieldStringValue = "Mayki \(d.string(from: Date())).txt"
        guard p.runModal() == .OK, let u = p.url else { return false }
        do { try text.write(to: u, atomically: true, encoding: .utf8); saved = true; return true } catch { problem = error.localizedDescription; return false }
    }

    /// The person changed a line: keep it, and remember the words for next time.
    func correct(_ id: Int, _ new: String) {
        guard let i = lines.firstIndex(where: { $0.id == id }), lines[i].text != new else { return }
        let old = lines[i].text, t = new.trimmingCharacters(in: .whitespacesAndNewlines)
        saved = false
        if t.isEmpty { lines.remove(at: i); return }
        lines[i].text = t; lines[i].translated = nil
        let speller = NSSpellChecker.shared, tongue = code
        let learned = memory.learn(from: old, to: t) { w in
            // Without a dictionary for the language, take every word for an everyday one: better to need two corrections.
            guard speller.availableLanguages.contains(where: { $0.hasPrefix(tongue) }) else { return true }
            return speller.checkSpelling(of: w, startingAt: 0, language: tongue, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        }
        justLearned = learned.last; if let l = learned.last { trace("learned \(l.wrong) > \(l.right) active \(l.active)") }
    }
    func forget(_ r: Memory.Rule) { memory.rules.removeAll { $0.id == r.id }; if justLearned?.id == r.id { justLearned = nil } }

    func setTranslation(_ id: Int, of original: String, _ t: String) {
        if let i = lines.firstIndex(where: { $0.id == id }), lines[i].text == original { lines[i].translated = t; trace("translated \(t)") }
    }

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
