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

start --file "$out/ar.aiff"; want '^final .*(المشروع|الاجتماع)' "a file becomes Arabic text" 120; want '^idle' "the file ends"; shot 1-file; quit
start --file "$out/ar.aiff" -AppleLanguages '(ar)' -AppleLocale ar_SA; want '^idle' "Arabic interface"; shot 2-arabic; quit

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
grep -q '^final .*\(جملة\|سكوت\)' "$log" && ok "keeps listening after a pause" || no "keeps listening after a pause"; quit

echo "--- translation"
start --file "$out/ar.aiff" --translate; sleep 12; shot 4-translate-ask
osascript -e 'tell application "System Events" to tell process "MaykiTranscript" to get name of every button of every sheet of every window' 2>&1
osascript -e 'tell application "System Events" to tell process "MaykiTranscript" to get entire contents of window 1' 2>&1 | tr ',' '\n' | grep -iE 'button|sheet' | head -20
want '^translated' "translates to English" 20; shot 5-translated; quit
[ $bad = 0 ] && echo "ALL PASSED" || { echo "$bad FAILED"; exit 1; }
