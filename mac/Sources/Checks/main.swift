// Copyright (c) 2026 Harith Alammash
// Run with: swift run Checks
import Foundation
import MaykiCore

var bad = 0, n = 0
func eq<V: Equatable>(_ got: V, _ want: V, _ what: String) { n += 1; if got != want { bad += 1; print("FAIL \(what): got \(got), want \(want)") } }
func L(_ name: String?, _ want: MicState, bare: Bool = true, id: String = "", pressed: Bool? = nil) { eq(MuteLabel.classify(name, id: id, bareMute: bare, pressed: pressed), want, "\"\(name ?? "nil")\" id=\(id) bare=\(bare)") }

// Teams
L("Mute (Ctrl+Shift+M)", .open, id: "microphone-button"); L("Unmute (Ctrl+Shift+M)", .muted, id: "microphone-button");
L("Mute mic", .open); L("Unmute mic", .muted); L("Mute mic (Ctrl+Shift+M)", .open, bare: false);
L("كتم الصوت", .open); L("إلغاء كتم الصوت", .muted); L("إلغاء الكتم", .muted); L("كتم صوت الميكروفون", .open);
L("إلغاء كتم صوت الميكروفون (Ctrl+Shift+M)", .muted, id: "microphone-button");
// Zoom
L("Mute, currently unmuted, Alt+A", .open); L("Unmute, currently muted, Alt+A", .muted); L("Mute my audio, Alt+A", .open); L("Unmute my audio", .muted);
// Meet in a browser
L("Turn off microphone (ctrl + d)", .open, bare: false); L("Turn on microphone (ctrl + d)", .muted, bare: false);
L("إيقاف الميكروفون (ctrl + d)", .open, bare: false); L("إيقاف تشغيل الميكروفون", .open, bare: false); L("تشغيل الميكروفون", .muted, bare: false);
// Discord keeps one label
L("Mute", .open, pressed: false); L("Mute", .muted, pressed: true);
// Other languages
let TB = "microphone-button";
for (m, u) in [ ("Couper le micro (Ctrl+Maj+M)", "Activer le micro (Ctrl+Maj+M)"), ("Silenciar (Ctrl+Mayús+M)", "Reactivar audio (Ctrl+Mayús+M)"), ("Stummschalten (STRG+UMSCHALT+M)", "Stummschaltung aufheben (STRG+UMSCHALT+M)"),
    ("Ativar mudo", "Desativar mudo"), ("Disattiva microfono", "Attiva microfono"), ("Mikrofonu kapat", "Mikrofonu aç"), ("SESİ KAPAT", "Sesi Aç"), ("Выключить микрофон", "Включить микрофон"), ("مائیک بند کریں", "مائیک آن کریں"),
    ("माइक्रोफ़ोन बंद करें", "माइक्रोफ़ोन चालू करें"), ("Matikan mikrofon", "Nyalakan mikrofon"), ("静音", "取消静音"), ("靜音", "取消靜音"), ("マイクをミュート", "マイクのミュートを解除"), ("음소거", "음소거 해제"), ("Stummschalten, derzeit nicht stumm", "Stummschaltung aufheben, derzeit stumm") ] { L(m, .open); L(u, .muted); L(m, .open, id: TB); L(u, .muted, id: TB); }
L("Mikrofon deaktivieren (Strg + D)", .open, bare: false); L("Désactiver le micro (ctrl + d)", .open, bare: false); L("Activar micrófono (Ctrl + D)", .muted, bare: false); L("打开麦克风", .muted, bare: false);
L("Désactiver le son", .unknown, bare: false); L("静音", .unknown, bare: false); L("Silenciar", .unknown, bare: false);
L("Silenciar a Sara", .unknown); L("Sara stummschalten", .unknown); L("Mikrofoneinstellungen", .unknown); L("Couper le micro de Sara", .unknown);
eq(MuteWords.overlap, false, "a label is never both");

// Not the user's mic
L("Mute", .unknown, bare: false); L("Unmute", .unknown, bare: false); L("Mute keyboard shortcut m", .unknown, bare: false);
L("Mute all", .unknown); L("Mute participant", .unknown); L("Mute Sara", .unknown); L("Unmute Ahmed Ali", .unknown); L("كتم صوت أحمد", .unknown); L("كتم صوت الجميع", .unknown);
L("Mute conversation", .unknown); L("Mute tab", .unknown); L("Mute notifications", .unknown); L("Leave", .unknown); L("", .unknown); L(nil, .unknown);
L("Microphone settings", .unknown); L("Open mic options", .unknown); L("More audio options", .unknown);

L("Mute microphone", .open, bare: false); L("Unmute microphone", .muted, bare: false); L("Unmute video", .unknown, bare: false)

// Mac shortcut signs
L("Mute (⌘+Shift+M)", .open); L("Turn off microphone (⌘ + d)", .open, bare: false); L("Mute my audio ⇧⌘A", .open); L("Unmute Audio", .muted); L("Mute Audio", .open); L("Unmute, ⌘⇧M", .muted)

// Interface languages
for t in Texts.all { eq(t.count, T.allCases.count, "words in " + t.code); for k in T.allCases { eq(t[k].trimmingCharacters(in: .whitespaces).isEmpty, false, "\(t.code) \(k)"); eq(t[k].contains("Windows"), false, "\(t.code) \(k) is about a Mac") } }
eq(Texts.pick("fr").code, "fr", "chosen language"); eq(Texts.pick("auto", system: ["ar-SA", "en"]).code, "ar", "Mac language"); eq(Texts.pick("auto", system: ["zh-Hans-SA"]).code, "zh", "Chinese"); eq(Texts.pick("auto", system: ["sv", "de-CH"]).code, "de", "second language"); eq(Texts.pick("auto", system: ["sv"]).code, "en", "falls back")

// Which app
eq(Apps.outerApp("/Applications/Google Chrome.app/Contents/Frameworks/X.framework/Helpers/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper"), "/Applications/Google Chrome.app", "helper inside the browser")
eq(Apps.outerApp("/usr/libexec/corespeechd"), nil, "system service"); eq(Apps.helper("/usr/libexec/avconferenced"), Apps.faceTime, "FaceTime"); eq(Apps.kind("some.new.app"), .other, "any other app")

// What is shown
let zoom = Apps.zoom, chrome = "com.google.Chrome"
func use(_ id: String, _ cap: Bool, _ b: MicState? = nil) -> Use { Use(id: id, name: id, capturing: cap, button: b) }
func see(_ u: [Use], mac: Bool = false, ours: Bool = false, can: Bool = true) -> Reading { Decide.reading(u, macMuted: mac, mutedByUs: ours, canMuteMac: can) }
eq(see([]).state, .idle, "nothing"); eq(see([use(zoom, true)]).state, .unknown, "no permission: in use, never a guess"); eq(see([use(zoom, true)]).canPress, true, "no permission: can mute the Mac"); eq(see([use(zoom, true)], can: false).canPress, false, "mic without a mute switch")
eq(see([use(zoom, true, .muted)]).state, .muted, "button says muted"); eq(see([use(zoom, true, .open)]).state, .open, "button says open"); eq(see([use(zoom, false, .muted)]).state, .muted, "joined muted without the mic"); eq(see([use(zoom, false, .unknown)]).state, .idle, "no button, no mic")
eq(see([use(zoom, true, .open)], mac: true).state, .muted, "muted for the Mac beats the button"); eq(see([use(zoom, true, .open)], mac: true).name, "Mac", "says who muted it")
eq(see([use(zoom, true, .muted), use(chrome, true)]).state, .unknown, "doubt beats muted"); eq(see([use(zoom, true, .open), use(chrome, true)]).id, zoom, "open beats doubt"); eq(see([use("com.apple.VoiceMemos", true)]).state, .open, "recorder")
eq(see([], mac: true, ours: true).state, .muted, "our own mute stays visible"); eq(see([], mac: true).state, .idle, "someone else's mute without a call")
eq(see([use(zoom, false, .open)], mac: true).state, .open, "a mic we can't see in use is not called muted")
let doubt = see([use(zoom, true)]), mutedMac = see([use(zoom, true)], mac: true), inApp = see([use(zoom, true, .muted)])
eq(Decide.press(seen: .unknown, now: doubt, appHasButton: false), .muteMac, "mute the Mac"); eq(Decide.press(seen: .muted, now: mutedMac, appHasButton: true), .unmuteMac, "lift it"); eq(Decide.press(seen: .muted, now: inApp, appHasButton: true), .appButton, "the app's own button")
eq(Decide.press(seen: .open, now: inApp, appHasButton: true), .nothing, "state changed since the click"); eq(Decide.press(seen: .muted, now: inApp, appHasButton: false), .nothing, "never opens a mic it can't reach")

// Talking while muted. Levels in 50 ms steps.
func feed(_ v: inout VoiceDetector, _ ms: Int, _ level: (Int) -> Float) -> Bool { var any = false; for t in stride(from: 0, to: ms, by: 50) where v.add(level(t), ms: 50) { any = true }; return any }
func speech(_ t: Int) -> Float { t % 400 < 250 ? 0.15 : 0.01 }
var v = VoiceDetector(); eq(feed(&v, 10000) { _ in 0.004 }, false, "silence"); eq(feed(&v, 1500, speech), true, "a sentence alerts within 1.5 s")
_ = feed(&v, 5000) { _ in 0.004 }; eq(v.add(0.004, ms: 50), false, "the alert ends after talking stops")
v = VoiceDetector(); eq(feed(&v, 20000) { $0 % 500 == 0 ? 0.4 : 0.005 }, false, "typing")
v = VoiceDetector(); eq(feed(&v, 3000) { $0 < 300 ? 0.5 : 0.005 }, false, "one cough")
v = VoiceDetector(); eq(feed(&v, 60000) { _ in 0.015 }, false, "fan noise"); eq(feed(&v, 2000) { $0 % 400 < 250 ? 0.2 : 0.015 }, true, "talking over the fan")

// Shortcut
eq(Hotkey.standard.text, "Ctrl+Alt+Shift+M", "default"); eq(Hotkey.standard.symbols, "⌃⌥⇧M", "signs"); eq(Hotkey.standard.allowed, true, "default allowed")
for k in ["Ctrl+Alt+J", "Alt+Cmd+K", "Ctrl+Cmd+M", "Ctrl+F9", "F13", "Ctrl+Shift+Space"] { eq(Hotkey.parse(k).text, k, "kept") }
for k in ["Ctrl+C", "Cmd+C", "Shift+Cmd+M", "Alt+Shift+A", "M", "Shift+A", "F5", "Ctrl+Alt", "", "junk"] { eq(Hotkey.parse(k).text, "Ctrl+Alt+Shift+M", "refused " + k) }
eq(Hotkey.parse(nil), .standard, "no setting")

print("\(n - bad)/\(n) passed"); exit(bad == 0 ? 0 : 1)
