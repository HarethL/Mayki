// Copyright (c) 2026 Harith Alammash
import Foundation

/// What the person corrected once, so that it comes out right the next time.
public struct Memory: Codable, Equatable {
    public struct Rule: Codable, Equatable, Identifiable {
        public var wrong: String, right: String, times: Int, common: Bool
        public var id: String { wrong + "→" + right }
        /// "بعد" for "بعض" may be a slip once; changing an everyday word everywhere needs the same correction twice.
        public var active: Bool { !common || times > 1 }
    }
    public var rules: [Rule] = []
    public init() {}

    /// Learns from a line before and after the person changed it. `isWord` says whether a single word is an everyday one.
    @discardableResult
    public mutating func learn(from old: String, to new: String, isWord: (String) -> Bool) -> [Rule] {
        var learned: [Rule] = []
        for (w, r) in Memory.changes(old, new) {
            let wrong = w.joined(separator: " "), right = r.joined(separator: " ")
            if let undo = rules.firstIndex(where: { Memory.key($0.right) == Memory.key(wrong) && Memory.key($0.wrong) == Memory.key(right) }) {
                rules.remove(at: undo); continue            // put back by hand: the rule was wrong
            }
            if let i = rules.firstIndex(where: { Memory.key($0.wrong) == Memory.key(wrong) }) {
                rules[i].times = rules[i].right == right ? rules[i].times + 1 : 1
                rules[i].right = right
                learned.append(rules[i])
            } else {
                let rule = Rule(wrong: wrong, right: right, times: 1, common: w.count == 1 && isWord(w[0]))
                rules.append(rule); learned.append(rule)
            }
        }
        return learned
    }

    public func apply(_ text: String) -> String {
        let live = rules.filter(\.active).map { ($0, Memory.words($0.wrong).map(Memory.key)) }.sorted { $0.1.count > $1.1.count }
        guard !live.isEmpty else { return text }
        let parts = Memory.words(text); var out: [String] = [], i = 0
        next: while i < parts.count {
            for (rule, wrong) in live where i + wrong.count <= parts.count {
                let here = parts[i ..< i + wrong.count].map(Memory.key)
                let tail = Memory.tail(parts[i + wrong.count - 1])
                if here == wrong { out.append(rule.right + tail); i += wrong.count; continue next }
                // و and ف and ب and ل and ك are written on the word that follows.
                if let f = here[0].first, "وفبلك".contains(f), wrong[0].count > 2, [String(here[0].dropFirst())] + here.dropFirst() == wrong {
                    out.append(String(f) + rule.right + tail); i += wrong.count; continue next
                }
            }
            out.append(parts[i]); i += 1
        }
        return out.joined(separator: " ")
    }

    /// Names to expect, for a recogniser that takes hints.
    public var hints: [String] { rules.filter(\.active).map(\.right) }

    static func words(_ t: String) -> [String] { t.split(whereSeparator: \.isWhitespace).map(String.init) }
    private static let edge = CharacterSet.punctuationCharacters.union(.symbols).union(.controlCharacters).union(CharacterSet(charactersIn: "\u{200E}\u{200F}\u{202A}\u{202B}\u{202C}"))
    static func bare(_ w: String) -> String { w.trimmingCharacters(in: edge) }
    static func tail(_ w: String) -> String {
        String(w.reversed().prefix { c in c.unicodeScalars.allSatisfy(edge.contains) }.reversed())
    }
    /// The same word whatever its hamza, its marks or its case.
    static func key(_ w: String) -> String {
        var s = ""
        for u in bare(w).lowercased().unicodeScalars {
            switch u {
            case "\u{064B}"..."\u{0652}", "\u{0670}", "\u{0640}": break
            case "أ", "إ", "آ", "ٱ": s.unicodeScalars.append("ا")
            case "ى": s.unicodeScalars.append("ي")
            case "ة": s.unicodeScalars.append("ه")
            default: s.unicodeScalars.append(u)
            }
        }
        return s
    }

    /// Runs of words that were replaced by other words. Added or removed words teach nothing.
    static func changes(_ old: String, _ new: String) -> [([String], [String])] {
        let a = words(old).map(bare).filter { !$0.isEmpty }, b = words(new).map(bare).filter { !$0.isEmpty }
        guard a.count < 2000, b.count < 2000 else { return [] }
        var l = [[Int]](repeating: [Int](repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in a.indices.reversed() { for j in b.indices.reversed() { l[i][j] = a[i] == b[j] ? l[i+1][j+1] + 1 : max(l[i+1][j], l[i][j+1]) } }
        var out: [([String], [String])] = [], w: [String] = [], r: [String] = [], i = 0, j = 0
        func close() { if (1...4).contains(w.count), (1...4).contains(r.count) { out.append((w, r)) }; w = []; r = [] }
        while i < a.count || j < b.count {
            if i < a.count, j < b.count, a[i] == b[j] { close(); i += 1; j += 1 }
            else if j == b.count || (i < a.count && l[i+1][j] >= l[i][j+1]) { w.append(a[i]); i += 1 }
            else { r.append(b[j]); j += 1 }
        }
        close()
        return out
    }
}
