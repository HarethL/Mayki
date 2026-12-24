// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>
    /// The options page: cards on a sheet of glass. Every change applies and saves at once, so there is no OK button.
    /// The glass shows a blurred picture of the screen taken just before the page opens.
    /// </summary>
    sealed class OptionsForm : GlassForm
    {
        const int Gap = 12;
        int columns = 1, columnWidth = 520;

        readonly Settings o;
        readonly Func<List<string>> appsNow;
        /// <summary>Turns the shortcut on or off; false when another program has it.</summary>
        readonly Func<bool, bool> listen;
        readonly Action changed, reopen;
        readonly List<Control>[] left, right;
        readonly List<Control> ignore = new List<Control>();
        readonly HotkeyBox box; readonly Panel boxRow; readonly Capsule[] actions;
        Rectangle field, credit;
        string shownApps;

        /// <param name="before">The page this one replaces, so that it stays where it was and is not in the new picture.</param>
        public OptionsForm(Settings o, Func<List<string>> appsNow, Action changed, Func<bool, bool> listen, Action reopen, Action demo, Action report, Action guide, OptionsForm before) : base(o.Text, o.Text[T.Options], before)
        {
            this.o = o; this.appsNow = appsNow; this.changed = changed; this.listen = listen; this.reopen = reopen;
            var t = o.Text;

            var slider = new Slider(sheet, t[T.Thickness], Settings.MinThickness, Settings.MaxThickness, o.Thickness, v => { o.Thickness = v; changed(); }) { Enabled = o.Border };
            var pos = Choice(t[T.Position], new[] { t[T.Top], t[T.TopRight], t[T.TopLeft], t[T.BottomRight], t[T.BottomLeft] }, Array.IndexOf(Settings.Positions, o.Position), i => o.Position = Settings.Positions[i]);
            var buttons = Check(t[T.Buttons], o.Buttons, v => o.Buttons = v);
            pos.Enabled = buttons.Enabled = o.Badge;

            var hint = new Note(sheet, t[T.ShortcutHint], t[T.ShortcutTaken]);
            Action<bool> say = taken => hint.Say(t[taken ? T.ShortcutTaken : T.ShortcutHint], taken);
            box = new HotkeyBox(o.Keys) { Enabled = o.Shortcut, AccessibleName = t[T.Shortcut], BorderStyle = BorderStyle.None, BackColor = sheet.Colors.Field, ForeColor = sheet.Colors.Text };
            // Off while the box has the keyboard, so the current combination can be typed into it.
            box.Enter += (s, e) => { listen(false); boxRow.Invalidate(); };
            box.Leave += (s, e) => { say(!listen(true)); boxRow.Invalidate(); };
            box.Chosen += h => { o.Keys = h; changed(); say(!listen(true)); listen(false); };
            box.Refused += () => say(false);
            boxRow = new Row(); boxRow.Controls.Add(box); boxRow.Paint += PaintField; boxRow.Click += (s, e) => box.Focus();
            var shortcut = Check(t[T.Shortcut], o.Shortcut, v => { o.Shortcut = box.Enabled = v; say(!listen(true)); });
            say(!listen(true));

            var codes = new[] { "auto" }.Concat(Texts.All.Select(x => x.Code)).ToArray();
            // The English word stays beside the translated one, so nobody gets stuck in a language they can't read.
            var lang = Choice(t.Code == "en" ? t[T.Language] : t[T.Language] + " (Language)", new[] { t[T.Auto] }.Concat(Texts.All.Select(x => x.Name)).ToArray(), Math.Max(0, Array.IndexOf(codes, o.Language)), i => { o.Language = codes[i]; reopen(); });

            left = new[]
            {
                new List<Control> { Check(t[T.Border], o.Border, v => o.Border = slider.Enabled = v), slider },
                new List<Control> { Check(t[T.Badge], o.Badge, v => o.Badge = pos.Enabled = buttons.Enabled = v), pos, buttons },
                new List<Control> { Choice(t[T.Colors], new[] { t[T.ColorsNormal], t[T.ColorsSwapped], t[T.ColorBlind] }, o.Colors, i => o.Colors = i), Choice(t[T.When], new[] { t[T.WhenAlways], t[T.WhenOpen], t[T.WhenMuted] }, o.When, i => o.When = i) }
            };
            right = new[]
            {
                new List<Control> { shortcut, boxRow, hint },
                new List<Control> { Check(t[T.TalkingAlert], o.TalkAlert, v => o.TalkAlert = v), Check(t[T.AllScreens], o.AllScreens, v => o.AllScreens = v), Check(t[T.Hide], o.HideFromShare, v => o.HideFromShare = v) },
                new List<Control> { lang, Check(t[T.Startup], Settings.AutoStart, v => Settings.AutoStart = v) },
                ignore
            };
            actions = new[] { new Capsule(sheet, t[T.Guide], t[T.Guide], guide), new Capsule(sheet, t[T.Demo], t[T.Demo], demo), new Capsule(sheet, t[T.Report], t[T.Report], report) };
            foreach (var c in left.Concat(right).SelectMany(x => x)) Controls.Add(c);
            Controls.AddRange(actions);

            FillApps(); Arrange();
            // One column where it fits, two on a lower screen. Even smaller screens get a smaller page instead of losing the last rows.
            if (full.Height > Area.Height * 0.96f) { columns = 2; columnWidth = 366; Arrange(); }
            FitScreen(Arrange);
            Place(before);
            Compose();
        }

        static string Credit { get { var v = typeof(OptionsForm).Assembly.GetName().Version; return "Mayki " + v.Major + "." + v.Minor + "   © 2026 Harith Alammash"; } }

        Switch Check(string text, bool on, Action<bool> set) { return new Switch(sheet, text, on, v => { set(v); changed(); }); }
        Select Choice(string label, string[] items, int current, Action<int> set) { return new Select(sheet, o.Text, label, items, current, i => { set(i); changed(); }); }

        /// <summary>Lists the apps using the mic now, plus the ignored ones.</summary>
        public void AppsChanged() { if (FillApps()) { Arrange(); Compose(); } }

        bool FillApps()
        {
            var apps = appsNow().Concat(o.Ignored).Distinct().OrderBy(x => x).ToArray(); var key = string.Join("|", apps);
            if (key == shownApps) return false;
            shownApps = key;
            foreach (var c in ignore) c.Dispose();
            ignore.Clear();
            if (apps.Length > 0) ignore.Add(new Note(sheet, o.Text[T.Ignore]));
            foreach (var exe in apps)
                ignore.Add(Check(Apps.Display(exe), o.Ignored.Contains(exe), v => { lock (o) { if (v) o.Ignored.Add(exe); else o.Ignored.Remove(exe); } }));
            int tab = 0;
            foreach (var c in ignore) Controls.Add(c);
            foreach (var c in left.Concat(right).SelectMany(x => x).Concat(actions).Concat(new[] { CloseButton })) c.TabIndex = tab++;
            return true;
        }

        /// <summary>Places the cards in two columns and sets the size of the page.</summary>
        void Arrange()
        {
            int side = sheet.Px(Side), gap = sheet.Px(Gap), cw = sheet.Px(columnWidth), width = 2 * side + columns * cw + (columns - 1) * gap, bottom = 0;
            cards.Clear(); lines.Clear();
            for (int col = 0; col < columns; col++)
            {
                int x = columns == 2 && (col == 1) != sheet.Rtl ? side + cw + gap : side, y = sheet.Px(Head);
                foreach (var card in (columns == 1 ? left.Concat(right) : col == 0 ? left : right).Where(c => c.Count > 0))
                {
                    int top = y; y += sheet.Px(4);
                    foreach (var c in card)
                    {
                        if (y > top + sheet.Px(4) && c != boxRow && !(c is Note)) lines.Add(new[] { x + sheet.Px(14), y, cw - sheet.Px(28) });
                        int h = c == boxRow ? sheet.Px(40) : ((IRow)c).HeightFor(cw);
                        c.SetBounds(x, y, cw, h); y += h;
                    }
                    y += sheet.Px(4);
                    cards.Add(new Rectangle(x, top, cw, y - top)); y += gap;
                }
                bottom = Math.Max(bottom, y);
            }
            box.Font = sheet.Font;
            field = new Rectangle(sheet.Px(14), sheet.Px(3), cw - sheet.Px(28), sheet.Px(32));
            box.SetBounds(field.X + sheet.Px(10), field.Y + (field.Height - box.PreferredHeight) / 2, field.Width - sheet.Px(20), box.PreferredHeight);

            // The buttons run on into another row when the words of a language are long.
            int at = side, row = bottom + sheet.Px(2), high = 0;
            foreach (var b in actions)
            {
                b.Size = b.Fit(); high = b.Height;
                if (at > side && at + b.Width > width - side) { at = side; row += high + sheet.Px(8); }
                b.Location = new Point(sheet.Rtl ? width - at - b.Width : at, row); at += b.Width + sheet.Px(8);
            }
            int free = width - side - at - sheet.Px(12); bool below = sheet.Measure(Credit, 10000).Width > free;
            credit = below ? new Rectangle(side, row + high + sheet.Px(6), width - 2 * side, sheet.Px(24)) : new Rectangle(sheet.Rtl ? side : width - side - free, row, free, high);
            Fix(new Size(width, below ? credit.Bottom + sheet.Px(6) : row + high + sheet.Px(16)));
        }

        protected override void Draw(Graphics g)
        {
            bool below = credit.X == sheet.Px(Side) && credit.Width == full.Width - 2 * credit.X;
            TextRenderer.DrawText(g, Credit, sheet.Font, credit, sheet.Colors.Soft, TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | (below ? TextFormatFlags.HorizontalCenter : sheet.Rtl ? TextFormatFlags.Left : TextFormatFlags.Right));
        }

        void PaintField(object s, PaintEventArgs e)
        {
            var g = sheet.Begin(boxRow, e); var r = new RectangleF(field.X + 0.5f, field.Y + 0.5f, field.Width - 1, field.Height - 1);
            Sheet.Fill(g, r, sheet.Px(10), sheet.Colors.Field);
            Sheet.Outline(g, r, sheet.Px(10), box.Focused ? sheet.Colors.Accent : sheet.Colors.Plain ? sheet.Colors.Text : sheet.Colors.Line, box.Focused ? 2 * sheet.K : 1);
        }

        sealed class Row : Panel { public Row() { DoubleBuffered = true; } protected override void OnPaintBackground(PaintEventArgs e) { } }
    }
}
