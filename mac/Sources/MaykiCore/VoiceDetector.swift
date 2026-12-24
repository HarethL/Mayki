// Copyright (c) 2026 Harith Alammash

/// Decides from loudness numbers alone whether someone is talking. The same rules as on Windows.
public struct VoiceDetector {
    static let quiet: Float = 0.02          // below about -34 dB counts as silence whatever the room
    static let overRoom: Float = 4          // speech stands this far above the room noise
    static let needMs = 500, holdMs = 3000

    var room: Float = 0.005, loud = 0, hold = 0
    public init() {}

    /// - peak: loudest sample since the last call, 0 to 1.
    public mutating func add(_ peak: Float, ms: Int) -> Bool {
        let isLoud = peak > max(Self.quiet, room * Self.overRoom)
        // Follow the room down fast and up slowly, so a fan is learned but a sentence is not.
        room += (peak - room) * min(1, Float(ms) / (peak < room ? 300 : 15000))
        // Speech has gaps between words; a key press or a cough is over before this fills up.
        loud = isLoud ? min(Self.needMs * 2, loud + ms) : max(0, loud - ms / 2)
        hold = loud >= Self.needMs ? Self.holdMs : max(0, hold - ms)
        return hold > 0
    }

    public mutating func reset() { loud = 0; hold = 0 }
}
