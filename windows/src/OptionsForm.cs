// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Linq;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>
    /// The options page: cards on a sheet of glass. Every change applies and saves at once, so there is no OK button.
    /// The glass shows a blurred picture of the screen taken just before the page opens.
    /// </summary>
    sealed class OptionsForm : Form
    {
        const int Gap = 12, Side = 20, Head = 66, Corner = 30;
        int columns = 1, columnWidth = 520;

        readonly Settings o;
        readonly Func<List<string>> appsNow;
        /// <summary>Turns the shortcut on or off; false when another program has it.</summary>
        readonly Func<bool, bool> listen;
        readonly Action changed, reopen, demo, report;
        readonly Sheet sheet;
        readonly Backdrop behind; Lens lens; ShadowLayer shadow;
        readonly List<Control>[] left, right;
        readonly List<Control> ignore = new List<Control>();
        readonly List<Rectangle> cards = new List<Rectangle>(); readonly List<int[]> lines = new List<int[]>();
        readonly HotkeyBox box; readonly Panel boxRow; readonly Capsule close, tryIt, save;
        Rectangle field; Size full;   // Windows cuts a window that is larger than the screen, so the wanted size is kept here
        string shownApps = "";

        /// <param name="before">The page this one replaces, so that it stays where it was and is not in the new picture.</param>
        public OptionsForm(Settings o, Func<List<string>> appsNow, Action changed, Func<bool, bool> listen, Action reopen, Action demo, Action report, OptionsForm before)
        {
            this.o = o; this.appsNow = appsNow; this.changed = changed; this.listen = listen; this.reopen = reopen; this.demo = demo; this.report = report;
            var t = o.Text; var screen = Screen.FromPoint(before != null ? before.Center : Cursor.Position); var area = screen.WorkingArea;
            AutoScaleMode = AutoScaleMode.None; FormBorderStyle = FormBorderStyle.None; MaximizeBox = false; StartPosition = FormStartPosition.Manual; DoubleBuffered = true; KeyPreview = true;
            Text = t[T.Options];
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }   // a plain window icon is fine if the file can't be read

            sheet = new Sheet { Colors = Palette.Now(), Rtl = t.Rtl };
            BackColor = sheet.Colors.Menu; ForeColor = sheet.Colors.Text;
            if (before != null) behind = before.behind;
            else if (!sheet.Colors.Plain) { var b = new Backdrop(); if (b.Grab(SystemInformation.VirtualScreen, 2, 4, 2)) behind = b; }
            SetScale(Native.ScaleAt(area.X + area.Width / 2, area.Y + area.Height / 2), t);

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
            close = new Capsule(sheet, "", "×", Close); tryIt = new Capsule(sheet, t[T.Demo], t[T.Demo], demo); save = new Capsule(sheet, t[T.Report], t[T.Report], report);
            CancelButton = close;
            foreach (var c in left.Concat(right).SelectMany(x => x)) Controls.Add(c);
            Controls.AddRange(new Control[] { tryIt, save, close });

            FillApps(); Arrange();
            // One column where it fits, two on a lower screen. Even smaller screens get a smaller page instead of losing the last rows.
            if (full.Height > area.Height * 0.96f) { columns = 2; columnWidth = 366; Arrange(); }
            for (int i = 0; i < 3 && (full.Height > area.Height || full.Width > area.Width); i++) { SetScale(sheet.K * 0.99f * Math.Min(area.Height / (float)full.Height, area.Width / (float)full.Width), t); Arrange(); }
            var at = before != null ? before.Location : new Point(area.X + (area.Width - Width) / 2, area.Y + (area.Height - Height) / 2);
            Location = new Point(Math.Max(area.X, Math.Min(area.Right - Width, at.X)), Math.Max(area.Y, Math.Min(area.Bottom - Height, at.Y)));
            Compose();
        }

        bool creditBelow;
        static string Credit { get { var v = typeof(OptionsForm).Assembly.GetName().Version; return "Mayki " + v.Major + "." + v.Minor + "   © 2026 Harith Alammash"; } }

        Point Center { get { return new Point(Left + Width / 2, Top + Height / 2); } }

        void SetScale(float k, Texts t)
        {
            sheet.K = k; sheet.Font?.Dispose(); sheet.Bold?.Dispose();
            sheet.Font = new Font(t.Font, 13.5f * k, GraphicsUnit.Pixel); sheet.Bold = Look.Medium(t, 18f * k);
        }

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
            foreach (var c in left.Concat(right).SelectMany(x => x).Concat(new Control[] { tryIt, save, close })) c.TabIndex = tab++;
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

            int at = side;
            foreach (var b in new[] { tryIt, save }) { b.Size = b.Fit(); b.Location = new Point(sheet.Rtl ? width - at - b.Width : at, bottom + sheet.Px(2)); at += b.Width + sheet.Px(8); }
            creditBelow = at + sheet.Px(12) + sheet.Measure(Credit, 10000).Width > width - side;
            close.Size = close.Fit(); close.Location = new Point(sheet.Rtl ? side : width - side - close.Width, (sheet.Px(Head) - close.Height) / 2);
            ClientSize = full = new Size(width, bottom + sheet.Px(2) + save.Height + sheet.Px(creditBelow ? 36 : 16));
            if (behind == null) return;
            // Windows cuts the window along this shape without smoothing; the glass is drawn a little inside it, over the picture, which hides the steps.
            using (var path = Look.Round(new RectangleF(-1, -1, full.Width + 2, full.Height + 2), sheet.Px(Corner))) { var old = Region; Region = new Region(path); old?.Dispose(); }
            lens = null; shadow?.Dispose(); shadow = null; if (Visible) Cast();
        }

        /// <summary>Paints the glass and the cards for the place where the page is now.</summary>
        void Compose()
        {
            int w = ClientSize.Width, h = ClientSize.Height; var p = sheet.Colors; var t = o.Text;
            var b = new Bitmap(w, h, PixelFormat.Format32bppRgb);
            using (var g = Graphics.FromImage(b))
            {
                g.Clear(p.Menu); g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                if (behind != null)
                {
                    if (lens == null) lens = new Lens(w, h, 0, sheet.Px(Corner), 16 * sheet.K, sheet.K);
                    Corners(g, w, h);
                    using (var glass = Backdrop.ToBitmap(lens.Draw(behind.Soft, behind.Sharp, Left, Top, p.Dark, Glass.Mix(p.Dark, true)), w, h, PixelFormat.Format32bppPArgb)) g.DrawImageUnscaled(glass, 0, 0);
                }
                g.SmoothingMode = SmoothingMode.AntiAlias;
                foreach (var c in cards)
                {
                    var r = new RectangleF(c.X + 0.5f, c.Y + 0.5f, c.Width - 1, c.Height - 1);
                    Sheet.Fill(g, r, sheet.Px(20), p.Card); if (p.Plain) Sheet.Outline(g, r, sheet.Px(20), p.Text, 1);
                }
                using (var f = new SolidBrush(p.Line)) foreach (var l in lines) g.FillRectangle(f, l[0], l[1], l[2], 1);

                int side = sheet.Px(Side), icon = sheet.Px(32), y = (sheet.Px(Head) - icon) / 2;
                RectangleF tile = new RectangleF(sheet.Rtl ? w - side - icon : side, y, icon, icon); var lilac = Color.FromArgb(201, 182, 255); float m = icon * 0.17f;
                Sheet.Fill(g, tile, icon * 0.27f, lilac);
                Look.Mic(g, new RectangleF(tile.X + m, tile.Y + m, icon - 2 * m, icon - 2 * m), Color.FromArgb(42, 18, 64), lilac, MicState.Open);
                int tx = side + icon + sheet.Px(10), tw = w - 2 * tx;
                sheet.Write(g, t[T.Options], new Rectangle(tx, 0, tw, sheet.Px(Head)), p.Text, sheet.Bold);

                                int used = save.Width + tryIt.Width + sheet.Px(20), cw = w - 2 * side - (creditBelow ? 0 : used);
                var place = creditBelow ? new Rectangle(side, save.Bottom + sheet.Px(6), cw, sheet.Px(24)) : new Rectangle(sheet.Rtl ? side : w - side - cw, save.Top, cw, save.Height);
                TextRenderer.DrawText(g, Credit, sheet.Font, place, p.Soft, TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | (creditBelow ? TextFormatFlags.HorizontalCenter : sheet.Rtl ? TextFormatFlags.Left : TextFormatFlags.Right));
                if (p.Plain) using (var pen = new Pen(p.Text)) g.DrawRectangle(pen, 0, 0, w - 1, h - 1);
            }
            var old = sheet.Back; sheet.Back = b; old?.Dispose();
            Invalidate(true);
        }

        /// <summary>Paints the screen behind the four corners, where the glass is round and the window is not quite.</summary>
        void Corners(Graphics g, int w, int h)
        {
            int n = sheet.Px(Corner);
            foreach (var at in new[] { new Point(0, 0), new Point(w - n, 0), new Point(0, h - n), new Point(w - n, h - n) })
            {
                var c = new int[n * n];
                for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) { behind.Sharp.At(Left + at.X + x + 0.5f, Top + at.Y + y + 0.5f, out float R, out float G, out float B); c[y * n + x] = 255 << 24 | (int)R << 16 | (int)G << 8 | (int)B; }
                using (var b = Backdrop.ToBitmap(c, n, n, PixelFormat.Format32bppRgb)) g.DrawImageUnscaled(b, at);
            }
        }

        void Cast() { if (behind != null && shadow == null) shadow = new ShadowLayer(Handle, new Rectangle(Location, full), sheet.Px(Corner), sheet.K, sheet.Colors.Dark); }

        void PaintField(object s, PaintEventArgs e)
        {
            var g = sheet.Begin(boxRow, e); var r = new RectangleF(field.X + 0.5f, field.Y + 0.5f, field.Width - 1, field.Height - 1);
            Sheet.Fill(g, r, sheet.Px(10), sheet.Colors.Field);
            Sheet.Outline(g, r, sheet.Px(10), box.Focused ? sheet.Colors.Accent : sheet.Colors.Plain ? sheet.Colors.Text : sheet.Colors.Line, box.Focused ? 2 * sheet.K : 1);
        }

        sealed class Row : Panel { public Row() { DoubleBuffered = true; } protected override void OnPaintBackground(PaintEventArgs e) { } }

        protected override CreateParams CreateParams { get { var c = base.CreateParams; if (behind == null) c.ClassStyle |= 0x20000; /* the plain shadow of Windows */ return c; } }
        protected override void OnShown(EventArgs e) { base.OnShown(e); Cast(); }
        protected override void OnVisibleChanged(EventArgs e) { base.OnVisibleChanged(e); if (!Visible) { shadow?.Dispose(); shadow = null; } }
        protected override void OnPaintBackground(PaintEventArgs e) { if (sheet?.Back != null) e.Graphics.DrawImageUnscaled(sheet.Back, 0, 0); else base.OnPaintBackground(e); }
        // The glass slides over the picture while the page is dragged.
        protected override void OnMove(EventArgs e) { base.OnMove(e); if (IsHandleCreated && Visible && WindowState == FormWindowState.Normal && behind != null) { shadow?.Follow(Location); Compose(); Update(); } }
        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (m.Msg == 0x84 && m.Result == new IntPtr(1)) m.Result = new IntPtr(2);   // any empty place drags the page
        }
        protected override void Dispose(bool d)
        {
            if (d) shadow?.Dispose();
            base.Dispose(d);
            if (d) { sheet.Back?.Dispose(); sheet.Font.Dispose(); sheet.Bold.Dispose(); }
        }
    }
}
