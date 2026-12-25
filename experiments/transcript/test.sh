#!/bin/bash
# Copyright (c) 2026 Harith Alammash
# Runs the built app on a throw-away test Mac: it edits the permission list and installs BlackHole, a virtual mic.
cd "$(dirname "$0")"; app="dist/Mayki Transcript.app"; id=io.github.harethl.mayki.transcript; out=$PWD/dist/test; mkdir -p "$out"; bad=0; log=$out/app.log
ok() { echo "ok    $1"; }; no() { echo "FAIL  $1"; bad=$((bad+1)); }
start() { : > "$log"; open --stdout "$log" --stderr "$log" "$app" --args --trace "$@"; }
want() { for _ in $(seq $(( ${3:-60} * 2 ))); do grep -qE "$1" "$log" && { ok "$2"; return; }; sleep 0.5; done; no "$2 (no '$1')"; tail -5 "$log"; }
quit() { grep -v '^partial' "$log" | cut -c1-300 | tail -25; pkill -TERM -x MaykiTranscript; for _ in $(seq 20); do pgrep -x MaykiTranscript >/dev/null || return; sleep 0.25; done; no "did not quit"; pkill -KILL -x MaykiTranscript; }
shot() { screencapture -x "$out/$1.png"; }
voice=$(say -v '?' | grep -m1 ar_ | sed 's/ *ar_.*//'); echo "Arabic voice: $voice"
text='السلام عليكم ورحمة الله. اليوم نراجع خطة المشروع. الاجتماع القادم يوم الأحد الساعة العاشرة صباحا.'
say -v "$voice" -o "$out/ar.aiff" "$text" || no "no Arabic voice"

( brew install --cask blackhole-2ch >/dev/null 2>&1; sudo killall coreaudiod ) & brew=$!

start --file="$out/ar.aiff"; want '^final .*(المشروع|الاجتماع)' "a file becomes Arabic text" 120; want '^idle' "the file ends"; shot 1-file; quit
start --file="$out/ar.aiff" -AppleLanguages '(ar)' -AppleLocale ar_SA; want '^idle' "Arabic interface"; shot 2-arabic; quit

echo "--- live, from a virtual mic"
wait $brew; sleep 4
cat > "$out/use.swift" <<'W'
import CoreAudio
var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
var l = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), z: UInt32 = 0
AudioObjectGetPropertyDataSize(1, &l, 0, nil, &z); var ids = [AudioObjectID](repeating: 0, count: Int(z) / 4); AudioObjectGetPropertyData(1, &l, 0, nil, &z, &ids)
for i in ids {
    var u = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), s: Unmanaged<CFString>?, k = UInt32(8), x = i
    AudioObjectGetPropertyData(i, &u, 0, nil, &k, &s)
    if (s?.takeRetainedValue() as String?) == "BlackHole2ch_UID" { print("mic set", AudioObjectSetPropertyData(1, &a, 0, nil, 4, &x)) }
}
W
swiftc -o "$out/use" "$out/use.swift" && "$out/use"
codesign -d -r- "$app" 2>/dev/null | sed -n 's/^.*designated => //p' | csreq -r- -b "$out/req.bin"
sudo sqlite3 "$HOME/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,csreq,indirect_object_identifier,flags) VALUES('kTCCServiceMicrophone','$id',0,2,2,1,X'$(xxd -p "$out/req.bin" | tr -d '\n')','UNUSED',0);"
sudo pkill -x tccd; sleep 1
start --listen --stop-after 28; sleep 5
say -v "$voice" -a "BlackHole 2ch" "$text"; want '^partial' "text shows while talking" 5; shot 3-live
lsof -nP -a -i -p "$(pgrep -x MaykiTranscript)" | tail -n +2 | tee "$out/net.txt"; [ -s "$out/net.txt" ] && no "opens a connection" || ok "no connection while listening"
sleep 4; say -v "$voice" -a "BlackHole 2ch" "هذه جملة ثانية بعد سكوت قصير."
want '^idle' "stops" 40; grep -q '^final .*\(المشروع\|الاجتماع\)' "$log" && ok "live Arabic text" || no "live Arabic text"
[ "$(grep -c '^final' "$log")" -ge 2 ] && ok "a pause ends a line" || no "a pause ends a line"
grep -q '^final .*\(جملة\|سكوت\)' "$log" && ok "keeps listening after a pause" || no "keeps listening after a pause"; quit

echo "--- translation"
start --file="$out/ar.aiff" --translate; sleep 8; shot 4-translate-ask
cat > "$out/tap.swift" <<'T'
import CoreGraphics
import Foundation
let a = CommandLine.arguments, p = CGPoint(x: Double(a[1])!, y: Double(a[2])!)
for n in 1...Int64(a[3])! { for t in [CGEventType.leftMouseDown, .leftMouseUp] {
    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!
    e.setIntegerValueField(.mouseEventClickState, value: n); e.post(tap: .cghidEventTap); usleep(40000) } }
T
swiftc -o "$out/tap" "$out/tap.swift"
# The sheet belongs to macOS and is not readable from here, so press by place (screen of 1024 x 768).
"$out/tap" 674 330 1; sleep 2; "$out/tap" 674 386 1; sleep 45; shot 5-translate-pressed; "$out/tap" 698 491 1
want '^translated' "translates to English" 90; shot 6-translated; quit; defaults write $id translate -bool false

echo "--- the better engine"
start --better; want '^better ready' "downloads and starts" 240; shot 7-better; quit
# Changes the first word, twice: it is an everyday word, so one correction alone must not touch it anywhere else.
fix() { start --file="$out/ar.aiff"; sleep 1; want '^idle' "$1" 60; "$out/tap" 690 164 2; sleep 0.5
    osascript -e 'tell application "System Events" to keystroke "Zubayr"'; sleep 0.5; shot "$2-typing"; osascript -e 'tell application "System Events" to key code 36'; sleep 1; shot "$2"; want "^learned .* > Zubayr active $3" "$4" 5; quit; }
fix "reads a file with it" 7-corrected false "learns from a correction"
fix "reads it again" 7-corrected-twice true "is sure after the second one"
start --file="$out/ar.aiff"; want '^final Zubayr' "and uses it the next time" 60; want '^idle' "ends" 20; shot 7-used
"$out/tap" 690 164 2; sleep 0.5; osascript -e 'tell application "System Events" to keystroke "Omar"'; sleep 0.5; "$out/tap" 614 568 1; sleep 1; shot 7-copied
pbpaste | grep -q '^Omar' && ok "copying takes in a word that is still being typed" || no "copying takes in a word that is still being typed"; quit; defaults delete $id memory
start --listen --stop-after 26; want '^better ready' "starts again from the disk" 20; sleep 2
say -v "$voice" -a "BlackHole 2ch" "$text"; sleep 3; say -v "$voice" -a "BlackHole 2ch" "هذه جملة ثانية بعد سكوت قصير."
lsof -nP -a -i -p "$(pgrep -x MaykiTranscript)" | tail -n +2 > "$out/net.txt"; [ -s "$out/net.txt" ] && no "opens a connection" || ok "no connection with it either"
want '^idle' "stops" 40; shot 8-better-live; [ "$(grep -c '^sentence' "$log")" -ge 2 ] && ok "cuts at the pause" || no "cuts at the pause"
grep -q '^final .*\(المشروع\|الاجتماع\)' "$log" && ok "live text from it" || no "live text from it"
grep -q '^final .*\(جملة\|سكوت\)' "$log" && ok "and after the pause" || no "and after the pause"; quit
[ $bad = 0 ] && echo "ALL PASSED" || { echo "$bad FAILED"; exit 1; }
