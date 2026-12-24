// Copyright (c) 2026 Harith Alammash
import AppKit
import AVFoundation
import MaykiCore

/// Background loop that works out the mic state and reports changes.
final class Watcher {
    struct Options { var ignored: Set<String> = [], readButtons = false, talkAlert = false }

    static let poll = 0.3, meter = 0.05, teamsProbe = 4.0
    static var trace = false

    private let changed: (Reading) -> Void
    private let queue = DispatchQueue(label: "mic-watcher"), lock = NSLock()
    private var shared = Options()
    var options: Options { get { lock.lock(); defer { lock.unlock() }; return shared } set { lock.lock(); shared = newValue; lock.unlock() } }

    // Below: only used on the queue.
    private let mac = MacMute(), loudness = Loudness()
    private var readers: [String: ButtonReader] = [:], voice = VoiceDetector(), talking = false
    private var prev = Reading(), teamsAt = -100.0, lastPress = "none", stopped = false, timer: DispatchSourceTimer?, sinceRead = 0.0

    init(_ changed: @escaping (Reading) -> Void) { self.changed = changed }

    func start() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: Self.meter, leeway: .milliseconds(10))
        t.setEventHandler { [weak self] in self?.tick() }
        timer = t; t.resume()
    }
    /// Waits for a running round, then gives the mic back the way Mayki found it.
    func stop() { queue.sync { stopped = true; timer?.cancel(); loudness.stop(); _ = mac.lift(onlyOurs: true) } }

    func press(_ seen: MicState) {
        queue.async { [self] in
            var now = read()
            // One reading can fail while the app or macOS is busy. Look again before giving up; a state that really changed is still not pressed.
            for _ in 0..<3 where now.state != seen { log("press waits: \(now.state), seen \(seen), permission \(ButtonReader.allowed)"); Thread.sleep(forTimeInterval: 0.1); now = read() }
            switch Decide.press(seen: seen, now: now, appHasButton: readers[now.id]?.found == true) {
            case .nothing: lastPress = "not possible"
            case .unmuteMac: lastPress = mac.lift(onlyOurs: false)
            case .appButton: lastPress = readers[now.id]?.press(seen) ?? "no button"; Thread.sleep(forTimeInterval: 0.12)   // the app needs a moment to change its label
            case .muteMac: lastPress = mac.mute()
            }
            log("press from \(seen): \(lastPress)")
            sinceRead = 0; round()
        }
    }

    private func log(_ s: String) { if Self.trace { FileHandle.standardError.write(Data((s + "\n").utf8)) } }

    private func tick() {
        if stopped { return }
        if loudness.running {
            let now = voice.add(loudness.take(), ms: Int(Self.meter * 1000))
            if now != talking { talking = now; var r = prev; r.talking = now && r.state == .muted; publish(r) }
        }
        sinceRead -= Self.meter
        if sinceRead <= 0 { round() }
    }

    private func round() {
        var r = read(); let o = options
        // The meter opens the mic, so it runs only while the app itself holds it, and only with permission.
        let listen = o.talkAlert && r.state == .muted && !r.wholeMac && usesNow.contains(r.id) && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        if listen != loudness.running { if listen { loudness.start() } else { loudness.stop(); voice.reset(); talking = false } }
        r.talking = talking && r.state == .muted
        publish(r)
        sinceRead = Self.poll
    }

    private func publish(_ r: Reading) {
        if r == prev { return }
        prev = r; log("\(r.state) \(r.id) talking=\(r.talking) canPress=\(r.canPress)")
        DispatchQueue.main.async { self.changed(r) }
    }

    private var usesNow: Set<String> = [], names: [String: String] = [:]

    private static func path(_ pid: pid_t) -> String {
        var b = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &b, UInt32(b.count)) > 0 ? String(cString: b) : ""
    }

    /// The bundle id of the app behind each recording process.
    private func recordingApps() -> Set<String> {
        var ids = Set<String>()
        for pid in CoreAudio.recording() {
            let p = Self.path(pid)
            if let h = Apps.helper(p) { ids.insert(h); names[h] = h == Apps.faceTime ? "FaceTime" : "Safari"; continue }
            guard let outer = Apps.outerApp(p) else { continue }
            let b = Bundle(path: outer), id = b?.bundleIdentifier ?? (outer as NSString).lastPathComponent
            // Prefer the name people see; macOS localises it.
            names[id] = (FileManager.default.displayName(atPath: outer) as NSString).replacingOccurrences(of: ".app", with: "")
            ids.insert(id)
        }
        return ids
    }

    func displayName(_ id: String) -> String {
        if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: "") }
        return id
    }

    private func button(_ id: String) -> MicState? {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { !$0.isTerminated })?.processIdentifier else {
            // macOS now and then forgets a running app for a moment. Keep its reader while the process lives.
            if let r = readers[id], kill(r.pid, 0) == 0 { return r.read() }
            readers[id] = nil; return nil
        }
        if readers[id]?.pid != pid { readers[id] = ButtonReader(id: id, pid: pid) }
        return readers[id]!.read()
    }

    private func read() -> Reading {
        let o = options
        let capturing = recordingApps().subtracting(o.ignored); usesNow = capturing
        var check = capturing
        let canRead = o.readButtons && ButtonReader.allowed
        if canRead {
            // Stay with a call whose button is still there even if the app let go of the mic while muted.
            for (id, r) in readers where r.found && !o.ignored.contains(id) { check.insert(id) }
            // Someone who joins Teams muted may not record at all. A second Teams window hints at a meeting.
            let now = ProcessInfo.processInfo.systemUptime
            if !check.contains(Apps.teams), !o.ignored.contains(Apps.teams), now - teamsAt >= Self.teamsProbe {
                teamsAt = now
                if let a = NSRunningApplication.runningApplications(withBundleIdentifier: Apps.teams).first {
                    let r = readers[Apps.teams] ?? ButtonReader(id: Apps.teams, pid: a.processIdentifier)
                    if r.windowCount > 1 { readers[Apps.teams] = r; check.insert(Apps.teams); names[Apps.teams] = names[Apps.teams] ?? displayName(Apps.teams) }
                }
            }
        } else if !readers.isEmpty { readers = [:] }

        let uses = check.map { id in Use(id: id, name: names[id] ?? id, capturing: capturing.contains(id), button: canRead && Apps.kind(id) != .recorder ? button(id) : nil) }
        for u in uses where !u.capturing && (u.button ?? .unknown) == .unknown { readers[u.id] = nil }
        let m = mac.state()
        return Decide.reading(uses, macMuted: m.muted, mutedByUs: m.byUs, canMuteMac: m.possible)
    }

    func report(_ done: @escaping (String) -> Void) {
        queue.async { [self] in
            let r = read(), o = options, v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
            var t = "Mayki \(v) for Mac  macOS \(ProcessInfo.processInfo.operatingSystemVersionString)  language=\(Locale.preferredLanguages.first ?? "")\n"
            t += "state=\(r.state) app=\(r.id) canPress=\(r.canPress) wholeMac=\(r.wholeMac)\nlast press: \(lastPress)\n"
            t += "accessibility permission=\(ButtonReader.allowed) option=\(o.readButtons)  mic permission=\(AVCaptureDevice.authorizationStatus(for: .audio).rawValue) talk alert=\(o.talkAlert)\n"
            for d in CoreAudio.mics { t += "mic: in use=\(CoreAudio.inUse(d)) has mute switch=\(CoreAudio.canMute(d)) muted=\(CoreAudio.isMuted(d))\n" }
            for pid in CoreAudio.recording() { let p = Self.path(pid); t += "recording: \(Apps.helper(p) ?? Apps.outerApp(p).map { ($0 as NSString).lastPathComponent } ?? (p as NSString).lastPathComponent)\n" }
            if ButtonReader.allowed {
                for a in NSWorkspace.shared.runningApplications { if let id = a.bundleIdentifier, usesNow.contains(id) || Apps.kind(id) == .meeting { t += "\(id):\n" + ButtonReader(id: id, pid: a.processIdentifier).describe() } }
            }
            DispatchQueue.main.async { done(t) }
        }
    }
}
