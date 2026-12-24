// Copyright (c) 2026 Harith Alammash
import Foundation

/// Meeting: its plain "Mute" button is about the mic. Recorder: it has no mute, so using the mic means it is open.
/// Browser and other: "Mute" may be about a video, so only a button that names the mic counts.
public enum AppKind { case meeting, browser, recorder, other }

/// What we know about each app, by bundle id.
public enum Apps {
    public static let teams = "com.microsoft.teams2", zoom = "us.zoom.xos", discord = "com.hnc.Discord", faceTime = "com.apple.FaceTime", safari = "com.apple.Safari"

    static let meeting: Set<String> = [teams, "com.microsoft.teams", zoom, "com.tinyspeck.slackmacgap", discord, faceTime,
        "com.cisco.webexmeetingsapp", "Cisco-Systems.Spark", "com.webex.meetingmanager", "com.skype.skype", "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram", "org.telegram.desktop",
        "org.whispersystems.signal-desktop", "com.viber.osx", "jp.naver.line.mac", "com.tencent.xinWeChat", "com.tencent.meeting", "com.ringcentral.glip", "com.logmein.goto",
        "com.larksuite.larkApp", "com.electron.lark", "com.alibaba.DingTalkMac", "org.jitsi.jitsi-meet", "im.riot.app", "Mattermost.Desktop", "chat.rocket", "com.facebook.archon"]
    static let browser: Set<String> = ["com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox", "com.brave.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser", "company.thebrowser.dia", "app.zen-browser.zen", "org.chromium.Chromium", safari]
    static let recorder: Set<String> = ["com.apple.VoiceMemos", "com.apple.QuickTimePlayerX", "org.audacityteam.audacity", "com.apple.garageband10"]

    public static func kind(_ id: String) -> AppKind { meeting.contains(id) ? .meeting : browser.contains(id) ? .browser : recorder.contains(id) ? .recorder : .other }

    /// The program a process belongs to, from its path: the outermost .app. Browsers and Teams use the mic in a helper app inside themselves.
    public static func outerApp(_ path: String) -> String? {
        guard let r = path.range(of: ".app/") else { return nil }
        return String(path[..<r.lowerBound]) + ".app"
    }

    /// System helpers that use the mic for an app. Everything else without an .app is a system service, such as the one listening for Siri, and is left out.
    public static func helper(_ path: String) -> String? {
        path.hasSuffix("/avconferenced") ? faceTime : path.contains("com.apple.WebKit.GPU") ? safari : nil
    }
}

/// What the screen shows.
public struct Reading: Equatable {
    public var state = MicState.idle, talking = false, canPress = false
    /// The mic is muted for the whole Mac, not in one app.
    public var wholeMac = false
    public var id = "", name = "", apps: [String] = []
    public init() {}
}

/// One app that uses the mic, or whose mute button is still there.
public struct Use {
    public var id: String, name: String, capturing: Bool
    /// What its mute button says; nil when Mayki may not read it or found none.
    public var button: MicState?
    public init(id: String, name: String, capturing: Bool, button: MicState?) { self.id = id; self.name = name; self.capturing = capturing; self.button = button }
}

public enum Decide {
    public static func state(_ u: Use, macMuted: Bool) -> MicState {
        if u.capturing && macMuted { return .muted }
        if u.capturing && Apps.kind(u.id) == .recorder { return .open }
        if let b = u.button, b == .open || b == .muted { return b }
        return u.capturing ? .unknown : .idle
    }

    /// - macMuted: every mic in use is muted for the whole Mac.
    /// - mutedByUs: Mayki muted the Mac and has not lifted it. It stays on screen, so nobody is left muted without knowing.
    /// - canMuteMac: a mic in use has a mute switch.
    public static func reading(_ uses: [Use], macMuted: Bool, mutedByUs: Bool, canMuteMac: Bool) -> Reading {
        var r = Reading()
        for u in uses.sorted(by: { $0.id < $1.id }) {
            let s = state(u, macMuted: macMuted)
            if s == .idle { continue }
            r.apps.append(u.id)
            if s > r.state {
                r.state = s; r.id = u.id; r.name = u.name; r.wholeMac = s == .muted && u.capturing && macMuted
                let ownButton = u.button == .open || u.button == .muted
                r.canPress = r.wholeMac || ownButton || s != .muted && canMuteMac
            }
        }
        if r.state == .idle && mutedByUs { r.state = .muted; r.wholeMac = true; r.canPress = true }
        if r.wholeMac { r.name = "Mac" }
        return r
    }

    public enum Press: Equatable { case nothing, unmuteMac, appButton, muteMac }
    /// What the mute button on the badge does. Nothing when the state changed since the person saw it.
    public static func press(seen: MicState, now: Reading, appHasButton: Bool) -> Press {
        guard now.state == seen, now.canPress else { return .nothing }
        return now.wholeMac ? .unmuteMac : appHasButton ? .appButton : seen == .muted ? .nothing : .muteMac
    }
}
