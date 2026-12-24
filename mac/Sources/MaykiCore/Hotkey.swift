// Copyright (c) 2026 Harith Alammash

/// A key combination, kept as text such as "Ctrl+Alt+Shift+M". Pure logic, no Mac calls.
public struct Hotkey: Equatable {
    public struct Mods: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
        public static let ctrl = Mods(rawValue: 1), alt = Mods(rawValue: 2), shift = Mods(rawValue: 4), cmd = Mods(rawValue: 8) }
    public var mods: Mods, key: Int
    public init(mods: Mods, key: Int) { self.mods = mods; self.key = key }

    /// The same as on Windows. Teams has ⌘⇧M, Zoom ⌘⇧A and Meet ⌘D, so none of those.
    public static let standard = Hotkey(mods: [.ctrl, .alt, .shift], key: 46)

    /// Virtual key codes of a Mac keyboard: the place of the key, whatever the typing language is.
    static let names: [Int: String] = {
        var d: [Int: String] = [49: "Space", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
                                122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
                                29: "0", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9"]
        for (c, k) in zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]) { d[k] = String(c) }
        return d
    }()

    /// A global shortcut is taken away from every other app, and ⌥ or ⇧ with a letter types a sign.
    /// So a letter needs ⌃ with one more, or ⌥⌘. A function key needs one. F13 to F20 may stand alone.
    public var allowed: Bool {
        guard let n = Self.names[key] else { return false }
        if n.count > 1, n.first == "F", let f = Int(n.dropFirst()) { return f >= 13 || !mods.isEmpty }
        let count = [Mods.ctrl, .alt, .shift, .cmd].filter { mods.contains($0) }.count
        return mods.contains(.ctrl) ? count >= 2 : mods.contains([.alt, .cmd])
    }

    static let order: [(Mods, String, String)] = [(.ctrl, "Ctrl", "⌃"), (.alt, "Alt", "⌥"), (.shift, "Shift", "⇧"), (.cmd, "Cmd", "⌘")]
    /// For the settings file.
    public var text: String { (Self.order.filter { mods.contains($0.0) }.map { $0.1 } + [Self.names[key] ?? ""]).joined(separator: "+") }
    /// For the screen: ⌃⌥⇧M.
    public var symbols: String { Self.order.filter { mods.contains($0.0) }.map { $0.2 }.joined() + (Self.names[key] ?? "") }

    public static func parse(_ s: String?) -> Hotkey {
        var h = Hotkey(mods: [], key: -1)
        for p in (s ?? "").split(separator: "+").map(String.init) {
            if let m = order.first(where: { $0.1 == p }) { h.mods.insert(m.0) } else { h.key = names.first { $0.value == p }?.key ?? -1 }
        }
        return h.allowed ? h : standard
    }
}
