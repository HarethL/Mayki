// Copyright (c) 2026 Harith Alammash
import AVFoundation
import Foundation
import Speech

public enum EngineError: Error { case notSupported, noFormat, badAudio }

/// Turns speech into text with the model that macOS keeps on the device. Nothing here opens a connection;
/// `prepare` asks macOS to fetch its own language model the first time a language is used.
public final class Engine {
    public struct Piece { public let text: String; public let final: Bool }

    private let transcriber: DictationTranscriber
    private let analyzer: SpeechAnalyzer
    private let input: AsyncStream<AnalyzerInput>
    private let feedInput: AsyncStream<AnalyzerInput>.Continuation
    private var format: AVAudioFormat?
    private var converter: AVAudioConverter?

    private let hints: [String]

    /// `hints` are words to expect, such as names that the person corrected before.
    public init(locale: Locale, hints: [String] = []) {
        self.hints = hints
        transcriber = DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [.punctuation],
                                           reportingOptions: [.volatileResults], attributeOptions: [])
        analyzer = SpeechAnalyzer(modules: [transcriber])
        (input, feedInput) = AsyncStream.makeStream(of: AnalyzerInput.self)
    }

    public static func locales() async -> [Locale] { await DictationTranscriber.supportedLocales }

    /// Makes sure that the language is on this Mac. `progress` is nil when nothing has to be fetched.
    public func prepare(_ progress: (Progress) -> Void = { _ in }) async throws {
        if await AssetInventory.status(forModules: [transcriber]) == .unsupported { throw EngineError.notSupported }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            progress(request.progress)
            try await request.downloadAndInstall()
        }
        format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        if format == nil { throw EngineError.noFormat }
        if !hints.isEmpty {
            let context = AnalysisContext(); context.contextualStrings[.general] = hints
            try await analyzer.setContext(context)
        }
        try await analyzer.prepareToAnalyze(in: format)
    }

    /// Text as it comes. A piece that is not final is replaced by the next one.
    public func pieces() -> AsyncThrowingStream<Piece, Error> {
        AsyncThrowingStream { out in
            let reading = Task {
                do {
                    for try await r in transcriber.results { out.yield(Piece(text: String(r.text.characters), final: r.isFinal)) }
                    out.finish()
                } catch { out.finish(throwing: error) }
            }
            out.onTermination = { _ in reading.cancel() }
        }
    }

    public func start() async throws { try await analyzer.start(inputSequence: input) }

    /// Called from one audio thread at a time.
    public func feed(_ buffer: AVAudioPCMBuffer) throws {
        guard let format else { throw EngineError.noFormat }
        if converter == nil || converter!.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format); converter?.primeMethod = .none
        }
        let size = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate) + 64
        guard let converter, let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: size) else { throw EngineError.badAudio }
        var given = false, problem: NSError?
        converter.convert(to: out, error: &problem) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true; status.pointee = .haveData; return buffer
        }
        if let problem { throw problem }
        if out.frameLength > 0 { feedInput.yield(AnalyzerInput(buffer: out)) }
    }

    public func feed(file: URL) throws {
        try Sound.read(file) { try feed($0) }
    }

    /// Settles what was said so far, at a pause, and keeps listening.
    public func settle() async throws { try await analyzer.finalize(through: nil) }

    /// Lets the last words come out, then ends `pieces`.
    public func finish() async throws { feedInput.finish(); try await analyzer.finalizeAndFinishThroughEndOfInput() }
    public func cancel() async { feedInput.finish(); await analyzer.cancelAndFinishNow() }
}
