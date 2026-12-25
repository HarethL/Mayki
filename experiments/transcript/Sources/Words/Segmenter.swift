// Copyright (c) 2026 Harith Alammash

/// Cuts sound into sentences at the pauses, and leaves the silence out. 16 kHz, one channel.
public struct Segmenter {
    static let frame = 480                                    // 30 ms
    static let longest = 28 * 16000, pause = 24, lead = 10    // 24 frames = 0.72 s

    private var rest: [Float] = [], voice: [Float] = [], before: [[Float]] = []
    private var floor: Float = 0.004, spoken = 0, quiet = 0, speaking = false
    public private(set) var level: Float = 0
    public init() {}

    public var isSpeaking: Bool { speaking }

    /// Returns the sentences that ended in these samples.
    public mutating func add(_ samples: [Float]) -> [[Float]] {
        rest += samples; var done: [[Float]] = [], at = 0
        while rest.count - at >= Segmenter.frame {
            let f = Array(rest[at ..< at + Segmenter.frame]); at += Segmenter.frame
            var sum: Float = 0; for x in f { sum += x * x }
            level = (sum / Float(f.count)).squareRoot()
            // The room's own noise: falls at once, rises slowly.
            floor = level < floor ? max(level, 0.0005) : min(floor * 1.002, 0.02)
            let loud = level > max(0.004, floor * 3)
            if speaking {
                voice += f
                if loud { spoken += 1; quiet = 0 } else { quiet += 1 }
                if quiet >= Segmenter.pause || voice.count >= Segmenter.longest { if let s = close() { done.append(s) } }
            } else {
                before.append(f); if before.count > Segmenter.lead { before.removeFirst() }
                if loud { speaking = true; spoken = 1; quiet = 0; voice = before.flatMap { $0 }; before = [] }
            }
        }
        rest.removeFirst(at)
        return done
    }

    public mutating func finish() -> [Float]? { speaking ? close() : nil }

    private mutating func close() -> [Float]? {
        defer { voice = []; speaking = false; spoken = 0; quiet = 0; before = [] }
        return spoken >= 6 ? voice : nil                      // shorter than 0.2 s is a click, not a word
    }
}
