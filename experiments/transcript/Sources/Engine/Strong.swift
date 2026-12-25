// Copyright (c) 2026 Harith Alammash
import AudioCommon
import CohereTranscribeASR
import Foundation

/// The stronger recogniser: Cohere Transcribe 2, running on this Mac. The only connection it makes is
/// the one-time download of the model, from huggingface.co.
public final class Strong: @unchecked Sendable {
    public enum Size: String, CaseIterable, Sendable {
        case nano, full
        var id: String { self == .nano ? "aufklarer/Cohere-Transcribe-2-Nano-MLX-8bit" : "aufklarer/Cohere-Transcribe-2-2B-MLX-8bit" }
        public var gigabytes: String { self == .nano ? "0.6" : "2.6" }
    }
    public static let languages: Set = ["ar", "zh", "nl", "en", "fr", "de", "el", "it", "ja", "ko", "pl", "pt", "es", "vi"]

    private let model: CohereTranscribeV2Model
    private let queue = DispatchQueue(label: "strong")          // one sentence at a time
    private init(_ m: CohereTranscribeV2Model) { model = m }

    static func folder(_ s: Size) -> URL {
        URL.applicationSupportDirectory.appending(path: "Mayki Transcript/\(s.id.split(separator: "/")[1])", directoryHint: .isDirectory)
    }
    private static func mark(_ s: Size) -> URL { folder(s).appending(path: "complete") }
    public static func isHere(_ s: Size) -> Bool { FileManager.default.fileExists(atPath: mark(s).path) }

    public static func download(_ s: Size, progress: @escaping @Sendable (Double) -> Void) async throws {
        try FileManager.default.createDirectory(at: folder(s), withIntermediateDirectories: true)
        try await HuggingFaceDownloader.downloadWeights(modelId: s.id, to: folder(s),
            additionalFiles: ["tokenizer.json", "tokenizer_config.json", "processor_config.json"], progressHandler: progress)
        try Data().write(to: mark(s))
    }
    public static func load(_ s: Size) async throws -> Strong { Strong(try await CohereTranscribeV2Model.fromDirectory(folder(s))) }

    public func text(_ samples: [Float], language: String) async -> String {
        await withCheckedContinuation { c in
            queue.async { c.resume(returning: self.model.transcribe(audio: samples, sampleRate: 16000, language: language)) }
        }
    }
}
