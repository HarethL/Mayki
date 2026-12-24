// Copyright (c) 2026 Harith Alammash
import CoreAudio
import Foundation

/// Asks macOS which programs use a mic and whether the mic is muted. It needs no permission and never opens the mic.
enum CoreAudio {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func at(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func number(_ o: AudioObjectID, _ a: AudioObjectPropertyAddress) -> UInt32? {
        var a = a, v: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &size, &v) == noErr ? v : nil
    }

    static func list(_ o: AudioObjectID, _ a: AudioObjectPropertyAddress) -> [AudioObjectID] {
        var a = a, size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(o, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(o, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    static func string(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> String? {
        var a = at(s), v: Unmanaged<CFString>?, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(o, &a, 0, nil, &size, &v) == noErr else { return nil }
        return v?.takeRetainedValue() as String?
    }

    /// The processes recording now, without Mayki itself.
    static func recording() -> [pid_t] {
        list(system, at(kAudioHardwarePropertyProcessObjectList)).compactMap { p in
            guard number(p, at(kAudioProcessPropertyIsRunningInput)) == 1, let pid = number(p, at(kAudioProcessPropertyPID)) else { return nil }
            return pid_t(bitPattern: pid) == getpid() ? nil : pid_t(bitPattern: pid)
        }
    }

    static var mics: [AudioObjectID] { list(system, at(kAudioHardwarePropertyDevices)).filter { !list($0, at(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)).isEmpty } }
    static var defaultMic: AudioObjectID? { number(system, at(kAudioHardwarePropertyDefaultInputDevice)).flatMap { $0 == 0 ? nil : $0 } }

    static let muteAt = at(kAudioDevicePropertyMute, kAudioObjectPropertyScopeInput)
    static func inUse(_ d: AudioObjectID) -> Bool { number(d, at(kAudioDevicePropertyDeviceIsRunningSomewhere)) == 1 }
    static func isMuted(_ d: AudioObjectID) -> Bool { number(d, muteAt) == 1 }
    static func uid(_ d: AudioObjectID) -> String { string(d, kAudioDevicePropertyDeviceUID) ?? "" }
    static func canMute(_ d: AudioObjectID) -> Bool {
        var a = muteAt, ok: DarwinBoolean = false
        return AudioObjectHasProperty(d, &a) && AudioObjectIsPropertySettable(d, &a, &ok) == noErr && ok.boolValue
    }
    /// - Returns: true only when the mic says it really changed.
    static func setMuted(_ d: AudioObjectID, _ on: Bool) -> Bool {
        var a = muteAt, v: UInt32 = on ? 1 : 0
        return AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v) == noErr && isMuted(d) == on
    }
}

/// Mutes the mic for the whole Mac, for people who don't give Mayki the Accessibility permission.
/// It remembers what it muted, also after a crash, so that it can always lift it.
final class MacMute {
    private let key = "mutedByMayki"
    private var ours: Set<String> { didSet { UserDefaults.standard.set(Array(ours), forKey: key) } }
    init() { ours = Set(UserDefaults.standard.stringArray(forKey: "mutedByMayki") ?? []) }

    struct State { var muted = false, byUs = false, possible = false }
    func state() -> State {
        let mics = CoreAudio.mics, used = mics.filter(CoreAudio.inUse)
        if !ours.isEmpty {
            // Someone may have lifted it elsewhere, for example in Audio MIDI Setup.
            let lifted = mics.filter { ours.contains(CoreAudio.uid($0)) && !CoreAudio.isMuted($0) }.map(CoreAudio.uid)
            if !lifted.isEmpty { ours.subtract(lifted) }
        }
        let present = Set(mics.map(CoreAudio.uid))
        return State(muted: !used.isEmpty && used.allSatisfy(CoreAudio.isMuted), byUs: !ours.isDisjoint(with: present), possible: !used.isEmpty && used.allSatisfy(CoreAudio.canMute))
    }

    func mute() -> String {
        let used = CoreAudio.mics.filter(CoreAudio.inUse); var failed = 0
        for d in used where !CoreAudio.isMuted(d) { if CoreAudio.setMuted(d, true) { ours.insert(CoreAudio.uid(d)) } else { failed += 1 } }
        return used.isEmpty ? "no mic in use" : failed == 0 ? "muted for the Mac" : "\(failed) mic(s) did not mute"
    }

    /// The button lifts every mute of the mics in use; quitting lifts only what Mayki did.
    func lift(onlyOurs: Bool) -> String {
        var failed = 0
        for d in CoreAudio.mics where CoreAudio.isMuted(d) && (ours.contains(CoreAudio.uid(d)) || !onlyOurs && CoreAudio.inUse(d)) {
            if CoreAudio.setMuted(d, false) { ours.remove(CoreAudio.uid(d)) } else { failed += 1 }
        }
        return failed == 0 ? "unmuted for the Mac" : "\(failed) mic(s) did not unmute"
    }
}

/// Measures how loud the mic is, for the "talking while muted" alert. Runs only while an app keeps the mic and is muted in that app.
final class Loudness {
    private var device: AudioObjectID = 0, proc: AudioDeviceIOProcID?
    private let lock = NSLock(); private var peak: Float = 0
    var running: Bool { proc != nil }

    func start() {
        guard proc == nil, let d = CoreAudio.defaultMic else { return }
        device = d
        // Only the loudest number is kept; the sound itself is dropped at once.
        let made = AudioDeviceCreateIOProcIDWithBlock(&proc, d, nil) { [weak self] _, input, _, _, _ in
            var top: Float = 0
            for b in UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)) {
                guard let p = b.mData?.assumingMemoryBound(to: Float.self) else { continue }
                for i in 0..<Int(b.mDataByteSize) / 4 { top = max(top, abs(p[i])) }
            }
            guard let self else { return }
            self.lock.lock(); self.peak = max(self.peak, top); self.lock.unlock()
        }
        if made != noErr || AudioDeviceStart(d, proc) != noErr { stop() }
    }
    func take() -> Float { lock.lock(); defer { peak = 0; lock.unlock() }; return peak.isFinite ? min(1, peak) : 0 }
    func stop() {
        guard let p = proc else { return }
        AudioDeviceStop(device, p); AudioDeviceDestroyIOProcID(device, p); proc = nil; _ = take()
    }
}
