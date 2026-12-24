// Copyright (c) 2026 Harith Alammash
// A stand-in for a meeting app: it keeps the mic open and has a mute button. Used only by tests/e2e.sh.
import AppKit
import CoreAudio

func address(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress { .init(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain) }
var mic: AudioObjectID = 0, size: UInt32 = 4, a = address(kAudioHardwarePropertyDefaultInputDevice)
AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &mic)
var proc: AudioDeviceIOProcID?
print("mic", mic, AudioDeviceCreateIOProcIDWithBlock(&proc, mic, nil) { _, _, _, _, _ in }, AudioDeviceStart(mic, proc)); fflush(stdout)

final class Call: NSObject {
    let b = NSButton(title: "Mute microphone", target: nil, action: nil)
    @objc func toggle() { b.title = b.title.hasPrefix("Mute") ? "Unmute microphone" : "Mute microphone"; print("button", b.title); fflush(stdout) }
}
let app = NSApplication.shared, call = Call()
app.setActivationPolicy(.regular)
let w = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 420, height: 220), styleMask: [.titled], backing: .buffered, defer: false)
w.title = "FakeCall"; w.contentView?.addSubview(call.b); call.b.frame = NSRect(x: 120, y: 90, width: 180, height: 32); call.b.target = call; call.b.action = #selector(Call.toggle)
w.makeKeyAndOrderFront(nil)
app.run()
