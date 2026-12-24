// Copyright (c) 2026 Harith Alammash
import Foundation

/// Ordered: with several apps the highest wins, so an open mic always shows and a doubt never shows as muted.
public enum MicState: Int, Comparable {
    case idle, muted, unknown, open
    public static func < (a: MicState, b: MicState) -> Bool { a.rawValue < b.rawValue }
}

/// Turns the accessible label of a mic button into a state. Pure logic, no Mac calls.
/// The label names the action, so "Mute" means the mic is open and "Unmute" means it is muted.
public enum MuteLabel {
    public static let teamsButtonId = "microphone-button"

    static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }
    static func hit(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
    static func cut(_ r: NSRegularExpression, _ s: String, _ with: String = "") -> String { r.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: with) }

    static let others = rx(#"\b(all|everyone|everybody|participants?|attendees?|notifications?|conversation|chat|channel|tab|site|speakers?|video|thread)\b|الكل|الجميع|مشارك|الاشعارات|المحادثه|المحادثة|الدردشة|القناة|علامة التبويب"#)
    static let micWord = rx(#"\b(mic|microphone|my audio)\b|ميكروفون|المايك"#)
    static let nowOpen = rx(#"currently unmuted|\b(mic|microphone) (is )?(on|unmuted)$"#)
    static let nowMuted = rx(#"currently muted|\b(mic|microphone) (is )?(off|muted)$"#)
    static let actionMute = rx(#"^mute\b|^turn off (your |the |my )?(mic|microphone)\b|^كتم|^(ايقاف|اغلاق)( تشغيل)? (الميكروفون|ميكروفون|المايك)"#)
    static let actionUnmute = rx(#"^unmute\b|^turn on (your |the |my )?(mic|microphone)\b|^الغاء (ال)?كتم|^تشغيل (الميكروفون|ميكروفون|المايك)"#)
    /// "Mute", "Mute my audio", "Mute mic"; not "Mute Sara".
    static let ownTarget = rx(#"^(un)?mute( (my |your |the )?(mic|microphone|audio|self|myself|yourself))?$|^(الغاء )?(ال)?كتم( (الصوت|صوتي|الميكروفون|ميكروفون|المايك))?$"#)
    static let hintBrackets = rx(#"\s*[\(\[][^\)\]]*[\)\]]\s*$"#)
    static let hintKeys = rx(#"[\s,]*(\b(ctrl|control|alt|option|shift|cmd|command)\s*\+|[⌘⇧⌥⌃]).*$"#)
    static let spaces = rx(#"\s+"#)

    public static func normalize(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "" }
        var b = String.UnicodeScalarView()
        for c in s.decomposedStringWithCanonicalMapping.lowercased().unicodeScalars {
            switch c.value {
            case 0x300...0x36F, 0x64B...0x655: continue                                 // accents and Arabic vowel marks
            case 0x200E, 0x200F, 0x640, 0x202A...0x202E, 0x2066...0x2069: continue      // direction marks and tatweel
            case 0x131: b.append("i")
            default: b.append(c.properties.isWhitespace ? " " : c)
            }
        }
        // Drop the shortcut hint: "Mute (⌘+Shift+M)", "Mute my audio, ⇧⌘A", "Unmute Ctrl+D".
        var t = cut(hintBrackets, String(b).precomposedStringWithCanonicalMapping)
        t = cut(hintKeys, t)
        return cut(spaces, t, " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
    }

    /// - bareMute: accept a label that does not mention the mic. False in browsers, where a video player has "Mute" too.
    /// - pressed: set when the app keeps one label and toggles the button (Discord): pressed means muted.
    /// - Returns: open or muted, or unknown when this is not the user's own mic button.
    public static func classify(_ name: String?, id: String = "", bareMute: Bool, pressed: Bool? = nil) -> MicState {
        let n = normalize(name)
        if n.isEmpty || n.count > 80 { return .unknown }
        let sure = id == teamsButtonId
        if !sure && hit(others, n) { return .unknown }
        if hit(nowOpen, n) { return .open }
        if hit(nowMuted, n) { return .muted }

        let other = MuteWords.find(n, needMicWord: !sure && !bareMute)
        if other != .unknown { return other == .open && pressed == true ? .muted : other }

        if !sure && !hit(micWord, n) && !(bareMute && hit(ownTarget, n)) { return .unknown }
        if hit(actionUnmute, n) { return .muted }
        if hit(actionMute, n) { return pressed == true ? .muted : .open }
        return .unknown
    }
}
