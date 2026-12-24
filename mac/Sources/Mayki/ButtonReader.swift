// Copyright (c) 2026 Harith Alammash
import AppKit
import ApplicationServices
import MaykiCore

/// Reads the mic button inside one app's windows through the Mac's accessibility interface. Presses it only through press.
/// Used only when the person turned this on and gave the Accessibility permission.
final class ButtonReader {
    static let rescan = 5.0, retry = 1.2, grace = 1.5, maxElements = 6000, maxTime = 1.2

    let id: String, pid: pid_t
    private let app: AXUIElement
    private var cached: AXUIElement?, lastScan = -100.0, lastSeen = -100.0, last = MicState.unknown
    var found: Bool { cached != nil }

    static var allowed: Bool { AXIsProcessTrusted() }

    init(id: String, pid: pid_t) {
        self.id = id; self.pid = pid; app = AXUIElementCreateApplication(pid)
        // A frozen app must not freeze the indicator.
        AXUIElementSetMessagingTimeout(app, 0.5)
        // Apps built on Chromium describe their buttons only after an assistive program asks.
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        if id == Apps.teams || Apps.kind(id) == .browser && id != Apps.safari { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
    }

    func read() -> MicState {
        let now = ProcessInfo.processInfo.systemUptime
        var s = MicState.unknown
        if let c = cached {
            s = Self.values(c).map { classify($0) } ?? .unknown
            if s == .unknown { cached = nil; lastScan = now - Self.retry }
        }
        if now - lastScan >= (cached != nil ? Self.rescan : Self.retry) {
            // A failed rescan does not throw away a button that still answers.
            if let (e, state) = scan() { cached = e; s = state }
            lastScan = ProcessInfo.processInfo.systemUptime
        }
        if s != .unknown { last = s; lastSeen = now; return s }
        // Apps rebuild their toolbar now and then. Hold the last answer briefly so the light does not flicker.
        if last != .unknown && now - lastSeen < Self.grace { return last }
        last = .unknown; return .unknown
    }

    /// Presses the app's own mic button, so the app and the indicator can't disagree.
    /// - seen: the state on screen when the person clicked. If it changed since, nothing is pressed.
    func press(_ seen: MicState) -> String {
        guard let e = cached else { return "no button" }
        guard let v = Self.values(e), classify(v) == seen else { return "state changed, not pressed" }
        if v.enabled == false { return "button disabled" }
        let r = AXUIElementPerformAction(e, kAXPressAction as CFString)
        return r == .success ? "pressed" : "press failed \(r.rawValue)"
    }

    struct Values { var role = "", names: [String] = [], domId = "", on: Bool?, enabled: Bool?, children: [AXUIElement] = [] }
    private static let wanted = [kAXRoleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, "AXDOMIdentifier", kAXValueAttribute, kAXEnabledAttribute, kAXChildrenAttribute] as CFArray

    private static func values(_ e: AXUIElement) -> Values? {
        var out: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(e, wanted, [], &out) == .success, let a = out as? [AnyObject], a.count == 7 else { return nil }
        var v = Values()
        v.role = a[0] as? String ?? ""
        v.names = [a[1], a[2]].compactMap { $0 as? String }.filter { !$0.isEmpty }
        v.domId = a[3] as? String ?? ""
        v.on = (a[4] as? NSNumber).map { $0.intValue == 1 }
        v.enabled = (a[5] as? NSNumber)?.boolValue
        v.children = a[6] as? [AXUIElement] ?? []
        return v
    }

    private func classify(_ v: Values) -> MicState {
        guard [kAXButtonRole, kAXCheckBoxRole, kAXMenuItemRole, "AXPopUpButton"].contains(v.role) else { return .unknown }
        for n in v.names {
            let s = MuteLabel.classify(n, id: v.domId, bareMute: Apps.kind(id) == .meeting, pressed: id == Apps.discord ? v.on : nil)
            if s != .unknown { return s }
        }
        return .unknown
    }

    /// Goes through the windows, nearest buttons first, and gives up in time in a very large window.
    private func walk(_ visit: (AXUIElement, Values) -> Bool) {
        var queue: [AXUIElement] = [], i = 0; let end = ProcessInfo.processInfo.systemUptime + Self.maxTime
        // Zoom names the action in its menu too, which is there even when its toolbar is hidden.
        for a in [kAXWindowsAttribute, id == Apps.zoom ? kAXMenuBarAttribute : ""] where !a.isEmpty {
            var v: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, a as CFString, &v) == .success, let v else { continue }
            if let l = v as? [AXUIElement] { queue += l } else if CFGetTypeID(v) == AXUIElementGetTypeID() { queue.append(v as! AXUIElement) }
        }
        while i < queue.count, i < Self.maxElements, ProcessInfo.processInfo.systemUptime < end {
            let e = queue[i]; i += 1
            guard let v = Self.values(e) else { continue }
            if visit(e, v) { return }
            queue += v.children
        }
    }

    private func scan() -> (AXUIElement, MicState)? {
        var best: (AXUIElement, MicState)?
        walk { e, v in
            let s = classify(v)
            if s != .unknown && s > (best?.1 ?? .idle) { best = (e, s) }
            return best?.1 == .open
        }
        return best
    }

    var windowCount: Int { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &v) == .success ? (v as? [AXUIElement])?.count ?? 0 : 0 }

    private static let interesting = try! NSRegularExpression(pattern: #"mute|\bmi[ck]|audio|كتم|ميكروفون|مايك|micr|микроф|звук|stumm|silenc|mudo|sesi|sessiz|bisu|suara|خاموش|مائیک|म्यूट|माइक|静音|靜音|麦克风|麥克風|ミュート|マイク|음소거|마이크"#, options: .caseInsensitive)

    /// For the diagnostic report: only buttons about the mic, and no window titles.
    func describe() -> String {
        var o = "", total = 0
        walk { _, v in
            total += 1
            guard [kAXButtonRole, kAXCheckBoxRole, kAXMenuItemRole, "AXPopUpButton"].contains(v.role) else { return false }
            let t = (v.names + [v.domId]).joined(separator: " / ")
            if Self.interesting.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil { o += "    \(v.role) \"\(t)\" on=\(v.on.map(String.init) ?? "-") -> \(classify(v))\n" }
            return false
        }
        return "    elements=\(total)\n" + o
    }
}
