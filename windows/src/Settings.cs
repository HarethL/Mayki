// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Microsoft.Win32;

namespace Mayki
{
    sealed class Settings
    {
        public bool Border = true, Badge = true, AllScreens = true, HideFromShare = true, TalkAlert = true, Buttons = true, Shortcut = true, Welcomed = false;
        public Hotkey Keys = Hotkey.Default;
        public int Colors = 0;            // 0 open green, 1 open red, 2 colour-blind
        public int When = 0;              // 0 always, 1 only open, 2 only muted
        public int Thickness = 5;         // in 96-dpi pixels, scaled per screen
        public const int MinThickness = 1, MaxThickness = 24;
        public string Language = "auto";

        public Texts Text { get { return Texts.For(Language); } }
        public static readonly string[] Positions = { "top", "top-right", "top-left", "bottom-right", "bottom-left" };
        public string Position = "top";
        public HashSet<string> Ignored = new HashSet<string>();

        static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Mayki");
        static readonly string FilePath = Path.Combine(Dir, "settings.txt");
        const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";

        public static Settings Load()
        {
            var s = new Settings();
            try
            {
                if (!File.Exists(FilePath)) return s;
                var d = File.ReadAllLines(FilePath).Select(l => l.Split(new[] { '=' }, 2)).Where(p => p.Length == 2).GroupBy(p => p[0]).ToDictionary(g => g.Key, g => g.Last()[1]);
                bool B(string k, bool def) { return d.TryGetValue(k, out var v) && bool.TryParse(v, out var b) ? b : def; }
                s.Border = B("border", true); s.Badge = B("badge", true); s.AllScreens = B("allScreens", true);
                s.HideFromShare = B("hideFromShare", true); s.TalkAlert = B("talkAlert", true); s.Buttons = B("buttons", true); s.Shortcut = B("shortcut", true); s.Welcomed = B("welcomed", false);
                if (d.TryGetValue("keys", out var keys)) s.Keys = Hotkey.Parse(keys);
                int N(string k, int def, int min, int max) { return d.TryGetValue(k, out var v) && int.TryParse(v, out var n) && n >= min && n <= max ? n : def; }
                s.Colors = N("colors", 0, 0, 2); s.When = N("when", 0, 0, 2); s.Thickness = N("thickness", 5, MinThickness, MaxThickness);
                if (d.TryGetValue("language", out var lang)) s.Language = lang;
                if (d.TryGetValue("position", out var pos) && Positions.Contains(pos)) s.Position = pos;
                if (d.TryGetValue("ignored", out var ig)) s.Ignored = new HashSet<string>(ig.Split(new[] { '|' }, StringSplitOptions.RemoveEmptyEntries));
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return s;
        }

        public void Save()
        {
            try
            {
                Directory.CreateDirectory(Dir);
                File.WriteAllLines(FilePath, new[] { "border=" + Border, "badge=" + Badge, "allScreens=" + AllScreens, "hideFromShare=" + HideFromShare,
                    "talkAlert=" + TalkAlert, "buttons=" + Buttons, "shortcut=" + Shortcut, "keys=" + Keys, "colors=" + Colors, "when=" + When, "thickness=" + Thickness, "language=" + Language, "welcomed=" + Welcomed, "position=" + Position, "ignored=" + string.Join("|", Ignored) });
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        public static bool AutoStart
        {
            get { using (var k = Registry.CurrentUser.OpenSubKey(RunKey)) return k?.GetValue("Mayki") != null; }
            set
            {
                using (var k = Registry.CurrentUser.CreateSubKey(RunKey))
                    if (value) k.SetValue("Mayki", "\"" + System.Windows.Forms.Application.ExecutablePath + "\""); else k.DeleteValue("Mayki", false);
            }
        }
    }
}
