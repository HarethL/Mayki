// Copyright (c) 2026 Harith Alammash
import AVFoundation

/// Turns any sound into the 16 kHz, one-channel samples that the stronger recogniser takes.
public final class Sound {
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    private var converter: AVAudioConverter?
    public init() {}

    public func samples(_ buffer: AVAudioPCMBuffer) -> [Float] {
        if converter == nil || converter!.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: format); converter?.primeMethod = .none }
        let size = AVAudioFrameCount(Double(buffer.frameLength) * 16000 / buffer.format.sampleRate) + 64
        guard let converter, let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: size) else { return [] }
        var given = false
        converter.convert(to: out, error: nil) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true; status.pointee = .haveData; return buffer
        }
        guard let c = out.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: c, count: Int(out.frameLength)))
    }

    public static func read(_ file: URL, _ use: (AVAudioPCMBuffer) throws -> Void) throws {
        let f = try AVAudioFile(forReading: file)
        while f.framePosition < f.length {
            try Task.checkCancellation()
            guard let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: 8192) else { throw EngineError.badAudio }
            try f.read(into: b)
            if b.frameLength == 0 { break }
            try use(b)
        }
    }
}
