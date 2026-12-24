#!/bin/bash
# Copyright (c) 2026 Harith Alammash
# Runs the built app against a stand-in for a meeting app. Only for a throw-away test Mac: it edits the permission list.
# Needs dist/Mayki.app, Homebrew and sudo. It installs BlackHole, a virtual mic.
cd "$(dirname "$0")/.."; out=$PWD/dist/test; mkdir -p "$out"; log=$out/mayki.log; id=io.github.harethl.mayki; bad=0
ok() { echo "ok    $1"; }; no() { echo "FAIL  $1"; bad=$((bad+1)); }
last() { grep -E '^(idle|muted|unknown|open) ' "$log" | tail -1; }
want() { for _ in $(seq 40); do last | grep -qE "^$1" && { ok "$2: $(last)"; return; }; sleep 0.25; done; no "$2: wanted $1, got $(last)"; }
shot() { screencapture -x "$out/$1.png" || echo "no screenshot $1"; }
start() { : > "$log"; open --stdout "$log" --stderr "$log" dist/Mayki.app --args --trace "$@"; for _ in $(seq 40); do pgrep -x Mayki >/dev/null && break; sleep 0.25; done; sleep 2; }
quit() { echo "--- log"; cat "$log"; pkill -TERM -x Mayki; for _ in $(seq 40); do pgrep -x Mayki >/dev/null || return; sleep 0.25; done; no "did not quit"; }
muted() { "$out/mic" get; }
keys() { osascript -e 'tell application "System Events" to key code 46 using {control down, option down, shift down}' || no "could not press the shortcut"; }

cat > "$out/mic.swift" <<'S'
import CoreAudio
var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), d: AudioObjectID = 0, n: UInt32 = 4
AudioObjectGetPropertyData(1, &a, 0, nil, &n, &d)
if CommandLine.arguments[1] == "use" {      // makes a device the default mic
    var l = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), z: UInt32 = 0
    AudioObjectGetPropertyDataSize(1, &l, 0, nil, &z); var ids = [AudioObjectID](repeating: 0, count: Int(z) / 4); AudioObjectGetPropertyData(1, &l, 0, nil, &z, &ids)
    for i in ids {
        var u = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), s: Unmanaged<CFString>?, k = UInt32(8)
        AudioObjectGetPropertyData(i, &u, 0, nil, &k, &s); var x = i
        if (s?.takeRetainedValue() as String?) == CommandLine.arguments[2] { print("set", AudioObjectSetPropertyData(1, &a, 0, nil, 4, &x)) }
    }
}
var m = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioObjectPropertyScopeInput, mElement: 0), v: UInt32 = 9
print(AudioObjectGetPropertyData(d, &m, 0, nil, &n, &v) == 0 ? "\(v)" : "none")
S
swiftc -o "$out/mic" "$out/mic.swift" || exit 1
fake=$out/FakeCall.app/Contents; mkdir -p "$fake/MacOS"; swiftc -o "$fake/MacOS/FakeCall" tests/FakeCall/main.swift || exit 1
cat > "$fake/Info.plist" <<'P'
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.fakecall</string><key>CFBundleExecutable</key><string>FakeCall</string><key>CFBundleName</key><string>FakeCall</string><key>NSMicrophoneUsageDescription</key><string>test</string></dict></plist>
P
codesign -s - -f "$out/FakeCall.app"
# Writes a permission into the list of this test Mac, as if the person had given it.
allow() {
  codesign -d -r- "$3" 2>/dev/null | sed -n 's/^.*designated => //p' | csreq -r- -b "$out/req.bin"
  sudo sqlite3 "$4" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,csreq,indirect_object_identifier,flags) VALUES('kTCCService$1','$2',0,2,$5,1,X'$(xxd -p "$out/req.bin" | tr -d '\n')','UNUSED',0);" || no "could not allow $1"
  sudo pkill -x tccd; sleep 1
}
allow Microphone test.fakecall "$out/FakeCall.app" "$HOME/Library/Application Support/com.apple.TCC/TCC.db" 2
echo "default mic mute switch: $(muted)"

defaults delete $id 2>/dev/null; start
pgrep -x Mayki >/dev/null && ok "starts" || no "starts"
sleep 1; shot 1-first-run; [ "$(defaults read $id welcomed)" = 1 ] && ok "guide noted as shown" || no "guide not noted"
quit; start; windows=$(osascript -e 'tell application "System Events" to count windows of process "Mayki"'); [ "$windows" = 0 ] && ok "guide opens only once" || no "windows at second start: $windows"

echo "--- without any permission"
open --stdout "$out/fakecall.log" --stderr "$out/fakecall.err" "$out/FakeCall.app"; sleep 2; cat "$out/fakecall.log"
want "unknown test.fakecall" "a call is seen, state unclear"; shot 2-unknown
grep -q "canPress=true" <<<"$(last)" && ok "can mute the Mac" || no "can mute the Mac"
keys; want "muted test.fakecall" "shortcut mutes the Mac"; [ "$(muted)" = 1 ] && ok "the mic is really muted" || no "mic mute is $(muted)"; shot 3-muted
keys; want "unknown test.fakecall" "shortcut lifts it"; [ "$(muted)" = 0 ] && ok "the mic is really open" || no "mic mute is $(muted)"
keys; want muted "muted again"; quit; [ "$(muted)" = 0 ] && ok "quitting gives the mic back" || no "after quitting mic mute is $(muted)"
start; want unknown "back"; keys; want muted "muted before a crash"; pkill -KILL -x Mayki; sleep 1; echo "after a crash: $(muted)"; start; want muted "still known after a crash"; quit; [ "$(muted)" = 0 ] && ok "crash mute lifted" || no "crash mute stayed"

echo "--- with the Accessibility permission"
allow Accessibility $id dist/Mayki.app "/Library/Application Support/com.apple.TCC/TCC.db" 4
defaults write $id readButtons -bool true; start
want "open test.fakecall" "reads the mute button"; shot 4-open
keys; want "muted test.fakecall" "presses the app's own button"; tail -1 "$out/fakecall.log"; for i in 1 2 3 4 5; do keys; want "open test.fakecall" "open again $i"; keys; want "muted test.fakecall" "muted again $i"; done
[ "$(muted)" = 0 ] && ok "the Mac itself stays unmuted" || no "mac mute is $(muted)"
pkill -x FakeCall; want idle "the call ends"
echo "--- talking while muted, with a loopback mic"
quit; brew install --cask blackhole-2ch >/dev/null 2>&1; sudo killall coreaudiod; sleep 5; "$out/mic" use BlackHole2ch_UID
allow Microphone $id dist/Mayki.app "$HOME/Library/Application Support/com.apple.TCC/TCC.db" 2
defaults write $id talkAlert -bool true; open --stdout "$out/fakecall.log" "$out/FakeCall.app"; sleep 2; start; want "open test.fakecall" "in a call"
say -a "BlackHole 2ch" "This is a sentence that somebody says for a few seconds." ; last | grep -q talking=true && no "alert while the mic is open" || ok "no alert while the mic is open"
keys; want "muted test.fakecall" "muted in the app"; sleep 3; last | grep -q talking=true && no "alert in silence" || ok "no alert in silence"
say -a "BlackHole 2ch" "This is a sentence that somebody says for quite a few seconds, long enough to warn them that nobody can hear it." & 
want "muted test.fakecall talking=true" "alert while talking muted"; shot 9-talking; wait; want "muted test.fakecall talking=false" "alert ends"
pkill -x FakeCall; want idle "the call ends"; defaults write $id talkAlert -bool false
defaults write $id language ar; quit; start --options; sleep 1; shot 5-options-ar; quit
defaults write $id language en; start --options; sleep 1; shot 6-options-en
quit
for n in 1 2 3 4; do start --guide $n; sleep 1; shot 7-guide-$n; quit >/dev/null; done
defaults write $id language ar; start --guide 3; sleep 1; shot 8-guide-ar; quit >/dev/null
start --report; sleep 1; quit

[ $bad = 0 ] && echo "ALL PASSED" || { echo "$bad FAILED"; exit 1; }
