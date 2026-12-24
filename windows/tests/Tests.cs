// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using Mayki;
using static Mayki.MicState;

int bad = 0, n = 0;
void Eq<T>(T got, T want, string what) { n++; if (!Equals(got, want)) { bad++; Console.WriteLine($"FAIL {what}: got {got}, want {want}"); } }
void L(string name, MicState want, bool bare = true, string id = "", bool? pressed = null) => Eq(MuteLabel.Classify(name, id, bare, pressed), want, $"\"{name}\" id={id} bare={bare}");

// Teams
L("Mute (Ctrl+Shift+M)", Open, id: "microphone-button"); L("Unmute (Ctrl+Shift+M)", Muted, id: "microphone-button");
L("Mute mic", Open); L("Unmute mic", Muted); L("Mute mic (Ctrl+Shift+M)", Open, bare: false);
L("كتم الصوت", Open); L("إلغاء كتم الصوت", Muted); L("إلغاء الكتم", Muted); L("كتم صوت الميكروفون", Open);
L("إلغاء كتم صوت الميكروفون (Ctrl+Shift+M)", Muted, id: "microphone-button");
// Zoom
L("Mute, currently unmuted, Alt+A", Open); L("Unmute, currently muted, Alt+A", Muted); L("Mute my audio, Alt+A", Open); L("Unmute my audio", Muted);
// Meet in a browser
L("Turn off microphone (ctrl + d)", Open, bare: false); L("Turn on microphone (ctrl + d)", Muted, bare: false);
L("إيقاف الميكروفون (ctrl + d)", Open, bare: false); L("إيقاف تشغيل الميكروفون", Open, bare: false); L("تشغيل الميكروفون", Muted, bare: false);
// Discord keeps one label
L("Mute", Open, pressed: false); L("Mute", Muted, pressed: true);
// Other languages
const string TB = "microphone-button";
foreach (var (m, u) in new[] { ("Couper le micro (Ctrl+Maj+M)", "Activer le micro (Ctrl+Maj+M)"), ("Silenciar (Ctrl+Mayús+M)", "Reactivar audio (Ctrl+Mayús+M)"), ("Stummschalten (STRG+UMSCHALT+M)", "Stummschaltung aufheben (STRG+UMSCHALT+M)"),
    ("Ativar mudo", "Desativar mudo"), ("Disattiva microfono", "Attiva microfono"), ("Mikrofonu kapat", "Mikrofonu aç"), ("SESİ KAPAT", "Sesi Aç"), ("Выключить микрофон", "Включить микрофон"), ("مائیک بند کریں", "مائیک آن کریں"),
    ("माइक्रोफ़ोन बंद करें", "माइक्रोफ़ोन चालू करें"), ("Matikan mikrofon", "Nyalakan mikrofon"), ("静音", "取消静音"), ("靜音", "取消靜音"), ("マイクをミュート", "マイクのミュートを解除"), ("음소거", "음소거 해제"), ("Stummschalten, derzeit nicht stumm", "Stummschaltung aufheben, derzeit stumm") })
{ L(m, Open); L(u, Muted); L(m, Open, id: TB); L(u, Muted, id: TB); }
L("Mikrofon deaktivieren (Strg + D)", Open, bare: false); L("Désactiver le micro (ctrl + d)", Open, bare: false); L("Activar micrófono (Ctrl + D)", Muted, bare: false); L("打开麦克风", Muted, bare: false);
L("Désactiver le son", Unknown, bare: false); L("静音", Unknown, bare: false); L("Silenciar", Unknown, bare: false);
L("Silenciar a Sara", Unknown); L("Sara stummschalten", Unknown); L("Mikrofoneinstellungen", Unknown); L("Couper le micro de Sara", Unknown);
Eq(MuteWords.Overlap, false, "a label is never both");

// Interface languages
foreach (var t in Texts.All) { Eq(t.Count, Enum.GetValues<T>().Length, "words in " + t.Code); foreach (var k in Enum.GetValues<T>()) if (k < (T)t.Count && t[k].Trim().Length == 0) Eq(t[k], "text", t.Code + " " + k); foreach (var k in new[] { T.Open, T.Muted, T.Unknown, T.Idle }) Eq(t[k].Length < 64, true, "tray limit " + t.Code + " " + k); }
Eq(Texts.For("fr").Code, "fr", "chosen language"); Eq(Texts.For("xx").Code != null, true, "unknown language falls back");

// Not the user's mic
L("Mute", Unknown, bare: false); L("Unmute", Unknown, bare: false); L("Mute keyboard shortcut m", Unknown, bare: false);
L("Mute all", Unknown); L("Mute participant", Unknown); L("Mute Sara", Unknown); L("Unmute Ahmed Ali", Unknown); L("كتم صوت أحمد", Unknown); L("كتم صوت الجميع", Unknown);
L("Mute conversation", Unknown); L("Mute tab", Unknown); L("Mute notifications", Unknown); L("Leave", Unknown); L("", Unknown); L(null, Unknown);
L("Microphone settings", Unknown); L("Open mic options", Unknown); L("More audio options", Unknown);

Eq(Open > Unknown && Unknown > Muted && Muted > Idle, true, "several apps: open wins, doubt beats muted");

var procs = new Dictionary<int, KeyValuePair<int, string>> { [1] = new(0, "explorer"), [10] = new(1, "ms-teams"), [11] = new(10, "msedgewebview2"), [12] = new(11, "msedgewebview2"), [20] = new(1, "chrome"), [30] = new(1, "msedgewebview2") };
Eq(Apps.Owner(12, procs), "ms-teams", "webview child"); Eq(Apps.Owner(20, procs), "chrome", "plain"); Eq(Apps.Owner(30, procs), "msedgewebview2", "orphan webview"); Eq(Apps.Owner(99, procs), null, "gone");

Eq(Apps.KindOf("some-new-app"), AppKind.Other, "any other app"); Eq(Apps.Display("some-new-app"), "some-new-app", "shown by its own name"); Eq(Apps.KindOf("audacity"), AppKind.Recorder, "recorder");
L("Mute microphone", Open, bare: false); L("Unmute microphone", Muted, bare: false); L("Unmute video", Unknown, bare: false);

// Talking while muted. Levels in 50 ms steps.
bool Feed(VoiceDetector v, Func<int, float> level, int ms) { bool any = false; for (int t = 0; t < ms; t += 50) any |= v.Add(level(t), 50); return any; }
float Speech(int t) => t % 400 < 250 ? 0.15f : 0.01f;
var vd = new VoiceDetector(); Eq(Feed(vd, t => 0.004f, 10000), false, "silence"); Eq(Feed(vd, Speech, 1500), true, "a sentence alerts within 1.5 s");
Eq(Feed(vd, t => 0.004f, 5000) && vd.Add(0.004f, 50), false, "the alert ends after talking stops");
vd = new VoiceDetector(); Eq(Feed(vd, t => t % 500 == 0 ? 0.4f : 0.005f, 20000), false, "typing");
vd = new VoiceDetector(); Eq(Feed(vd, t => t < 300 ? 0.5f : 0.005f, 3000), false, "one cough");
vd = new VoiceDetector(); Eq(Feed(vd, t => 0.015f, 60000), false, "fan noise"); Eq(Feed(vd, t => t % 400 < 250 ? 0.2f : 0.015f, 2000), true, "talking over the fan");
vd = new VoiceDetector(); Eq(Feed(vd, t => 0f, 10000), false, "mic muted in Windows sends zeros");

// Shortcut
Eq(Hotkey.Default.ToString(), "Ctrl+Alt+Shift+M", "default"); Eq(Hotkey.Default.Allowed, true, "default allowed");
foreach (var k in new[] { "Ctrl+Alt+J", "Ctrl+F9", "F13", "Pause", "Ctrl+Shift+Space", "Alt+Shift+F4" }) Eq(Hotkey.Parse(k).ToString(), k, "kept");
foreach (var k in new[] { "Ctrl+C", "M", "Shift+A", "F5", "Alt+F4", "Ctrl+F4", "Ctrl+Alt", "", "junk", null }) Eq(Hotkey.Parse(k).ToString(), "Ctrl+Alt+Shift+M", "refused " + k);

// Glass: every text stays readable over any grey, light and dark, badge and page
foreach (bool dark in new[] { true, false })
    foreach (bool page in new[] { true, false })
        for (int grey = 0; grey <= 255; grey += 51)
        {
            var back = new Picture { P = new int[100 * 40], W = 100, H = 40, Scale = 4 }; Array.Fill(back.P, 255 << 24 | grey << 16 | grey << 8 | grey);
            var soft = back.Soften(2, 2); Eq(soft.P[500] & 255, grey, "blur keeps a flat colour");
            var g = new Lens(400, 160, 26, 200, 11, 1).Draw(soft, back, 0, 0, dark, Glass.Mix(dark, page)); int mid = g[80 * 400 + 200];
            Eq(mid >>> 24, 255, "the middle covers"); Eq(g[0] >>> 24 < 6, true, "corners are clear");
            foreach (bool quiet in new[] { false, true }) Eq(Glass.Contrast(mid & 0xFFFFFF, Glass.Ink(dark, quiet)) >= (quiet ? 3.8f : 4.5f), true, $"contrast dark={dark} page={page} quiet={quiet} over {grey}: {Glass.Contrast(mid & 0xFFFFFF, Glass.Ink(dark, quiet)):0.0}");
        }
var solid = new Lens(400, 96, 26, 44, 11, 1).Draw(null, null, 0, 0, true, 1); Eq(Glass.Contrast(solid[48 * 400 + 200] & 0xFFFFFF, 0xFFFFFF) > 10, true, "solid glass");
Eq(Glass.IsDark(140, true), true, "stays dark"); Eq(Glass.IsDark(140, false), false, "stays light");

Console.WriteLine($"{n - bad}/{n} passed"); return bad;
