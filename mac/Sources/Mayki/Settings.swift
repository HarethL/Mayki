// Copyright (c) 2026 Harith Alammash
import Foundation
import MaykiCore
import ServiceManagement

/// Everything the person chose. Kept in the Mac's own per-user preferences.
struct Settings: Equatable {
    static let positions: [(String, T)] = [("top", .top), ("top-right", .topRight), ("top-left", .topLeft), ("bottom-right", .bottomRight), ("bottom-left", .bottomLeft)]
    static let thicknessRange = 1.0...24.0

    var border = true, badge = true, allScreens = true, hideFromShare = true, buttons = true, shortcut = true
    /// Off until the person turns them on, because each needs a permission.
    var talkAlert = false, readButtons = false
    var keys = Hotkey.standard
    var colors = 0          // 0 open green, 1 open red, 2 colour-blind
    var when = 0            // 0 always, 1 only open, 2 only muted
    var thickness = 5.0
    var language = "auto", position = "top"
    var ignored: Set<String> = []

    var text: Texts { Texts.pick(language) }

    static var firstRun: Bool { UserDefaults.standard.object(forKey: "border") == nil }

    static func load() -> Settings {
        let d = UserDefaults.standard; var s = Settings()
        func b(_ k: String, _ v: inout Bool) { if let x = d.object(forKey: k) as? Bool { v = x } }
        b("border", &s.border); b("badge", &s.badge); b("allScreens", &s.allScreens); b("hideFromShare", &s.hideFromShare); b("buttons", &s.buttons)
        b("shortcut", &s.shortcut); b("talkAlert", &s.talkAlert); b("readButtons", &s.readButtons)
        if let k = d.string(forKey: "keys") { s.keys = Hotkey.parse(k) }
        if let n = d.object(forKey: "colors") as? Int, 0...2 ~= n { s.colors = n }
        if let n = d.object(forKey: "when") as? Int, 0...2 ~= n { s.when = n }
        if let n = d.object(forKey: "thickness") as? Double, thicknessRange ~= n { s.thickness = n }
        if let l = d.string(forKey: "language") { s.language = l }
        if let p = d.string(forKey: "position"), positions.contains(where: { $0.0 == p }) { s.position = p }
        s.ignored = Set(d.stringArray(forKey: "ignored") ?? [])
        return s
    }

    func save() {
        let d = UserDefaults.standard
        for (k, v) in [("border", border), ("badge", badge), ("allScreens", allScreens), ("hideFromShare", hideFromShare), ("buttons", buttons), ("shortcut", shortcut), ("talkAlert", talkAlert), ("readButtons", readButtons)] { d.set(v, forKey: k) }
        d.set(keys.text, forKey: "keys"); d.set(colors, forKey: "colors"); d.set(when, forKey: "when"); d.set(thickness, forKey: "thickness")
        d.set(language, forKey: "language"); d.set(position, forKey: "position"); d.set(ignored.sorted(), forKey: "ignored")
    }

    /// Starts Mayki at login for this person only, which needs no administrator.
    static var atLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSLog("Mayki: open at login: \(error.localizedDescription)") } }
    }
}
