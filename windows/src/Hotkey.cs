// Copyright (c) 2026 Harith Alammash
using System.Collections.Generic;
using System.Linq;

namespace Mayki
{
    /// <summary>A key combination, kept as text such as "Ctrl+Alt+Shift+M". Pure logic, no Windows calls.</summary>
    public struct Hotkey
    {
        public const int Alt = 1, Ctrl = 2, Shift = 4;      // the values RegisterHotKey takes
        /// <summary>Teams has Ctrl+Shift+M, Word has Ctrl+Alt+M and Windows has Win+Alt+K, so none of those.</summary>
        public static readonly Hotkey Default = new Hotkey { Mods = Ctrl | Alt | Shift, Key = 'M' };

        public int Mods, Key;

        static readonly Dictionary<int, string> Names = MakeNames();
        static Dictionary<int, string> MakeNames()
        {
            var d = new Dictionary<int, string> { [0x13] = "Pause", [0x20] = "Space", [0x2D] = "Insert", [0x24] = "Home", [0x23] = "End", [0x21] = "PageUp", [0x22] = "PageDown" };
            for (int c = 'A'; c <= 'Z'; c++) d[c] = ((char)c).ToString();
            for (int c = '0'; c <= '9'; c++) d[c] = ((char)c).ToString();
            for (int i = 1; i <= 24; i++) d[0x6F + i] = "F" + i;
            return d;
        }

        /// <summary>
        /// A global shortcut is taken away from every other app. So a letter needs two of Ctrl, Alt and Shift, which keeps
        /// Ctrl+C and typing safe, and a function key needs one. F13 to F24 and Pause may stand alone.
        /// </summary>
        public bool Allowed
        {
            get
            {
                if (!Names.ContainsKey(Key)) return false;
                int n = (Mods & Alt) / Alt + (Mods & Ctrl) / Ctrl + (Mods & Shift) / Shift;
                if (Key >= 0x7C && Key <= 0x87 || Key == 0x13) return true;
                if (Key >= 0x70 && Key <= 0x7B) return n >= 1 && !(Key == 0x73 && (Mods & Shift) == 0);   // Alt+F4 and Ctrl+F4 close things
                return n >= 2;
            }
        }

        public override string ToString()
        {
            var p = new List<string>();
            if ((Mods & Ctrl) != 0) p.Add("Ctrl");
            if ((Mods & Alt) != 0) p.Add("Alt");
            if ((Mods & Shift) != 0) p.Add("Shift");
            if (Names.TryGetValue(Key, out var k)) p.Add(k);
            return string.Join("+", p);
        }

        public static Hotkey Parse(string s)
        {
            var h = new Hotkey();
            foreach (var p in (s ?? "").Split('+'))
                if (p == "Ctrl") h.Mods |= Ctrl; else if (p == "Alt") h.Mods |= Alt; else if (p == "Shift") h.Mods |= Shift;
                else h.Key = Names.FirstOrDefault(n => n.Value == p).Key;
            return h.Allowed ? h : Default;
        }
    }
}
