// Copyright (c) 2026 Harith Alammash
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Mayki
{
    /// <summary>Colours of the options page. Follows the light, dark and high contrast settings of Windows.</summary>
    sealed class Palette
    {
        public Color Text, Soft, Error, Accent, OnAccent, Off, Menu, Field; public Color Card, Key, Line; public bool Plain, Dark;

        public static Palette Now()
        {
            if (SystemInformation.HighContrast)
                return new Palette { Plain = true, Text = SystemColors.WindowText, Soft = SystemColors.WindowText, Error = SystemColors.WindowText, Accent = SystemColors.Highlight, OnAccent = SystemColors.HighlightText, Off = SystemColors.GrayText,
                    Menu = SystemColors.Window, Field = SystemColors.Window, Card = SystemColors.Window, Key = SystemColors.Window, Line = SystemColors.WindowText };
            return WindowsIsDark
                ? new Palette { Dark = true, Text = Color.White, Soft = Color.FromArgb(226, 226, 232), Error = Color.FromArgb(255, 184, 178), Accent = Color.FromArgb(143, 107, 245), OnAccent = Color.White, Off = Color.FromArgb(150, 150, 158),
                    Menu = Color.FromArgb(46, 45, 52), Field = Color.FromArgb(70, 69, 77), Card = Color.FromArgb(19, 255, 255, 255), Key = Color.FromArgb(40, 255, 255, 255), Line = Color.FromArgb(34, 255, 255, 255) }
                : new Palette { Text = Color.FromArgb(23, 23, 27), Soft = Color.FromArgb(66, 66, 76), Error = Color.FromArgb(164, 20, 20), Accent = Color.FromArgb(122, 79, 224), OnAccent = Color.White, Off = Color.FromArgb(140, 140, 150),
                    Menu = Color.FromArgb(250, 249, 252), Field = Color.FromArgb(252, 252, 254), Card = Color.FromArgb(107, 255, 255, 255), Key = Color.FromArgb(24, 23, 23, 27), Line = Color.FromArgb(24, 23, 23, 27) };
        }

        public static bool WindowsIsDark { get { using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize")) return k?.GetValue("AppsUseLightTheme") is int v && v == 0; } }

        /// <summary>Gives a menu the look of the page.</summary>
        public void Style(ContextMenuStrip m, Texts t)
        {
            m.Font = new Font(t.Font, 10f); m.RightToLeft = t.Rtl ? RightToLeft.Yes : RightToLeft.No;
            if (Plain) return;
            m.Renderer = new MenuLook(this); m.BackColor = Menu; m.ForeColor = Text; m.Padding = new Padding(4, 6, 4, 6);
            foreach (ToolStripItem i in m.Items) if (i is ToolStripMenuItem) i.Padding = new Padding(0, 4, 0, 4);
            m.HandleCreated -= Round; m.HandleCreated += Round;
        }
        static void Round(object m, EventArgs e) { Native.RoundCorners(((Control)m).Handle); }

        sealed class MenuLook : ToolStripProfessionalRenderer
        {
            readonly Palette p;
            public MenuLook(Palette p) { this.p = p; RoundedEdges = false; }
            protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e) { e.Graphics.Clear(p.Menu); }
            protected override void OnRenderImageMargin(ToolStripRenderEventArgs e) { }
            protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e) { using (var pen = new Pen(p.Line)) e.Graphics.DrawRectangle(pen, 0, 0, e.ToolStrip.Width - 1, e.ToolStrip.Height - 1); }
            protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e) { using (var pen = new Pen(p.Line)) e.Graphics.DrawLine(pen, 12, e.Item.Height / 2, e.Item.Width - 12, e.Item.Height / 2); }
            protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e)
            {
                if (!e.Item.Selected || !e.Item.Enabled) return;
                e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
                using (var path = Look.Round(new RectangleF(3, 0, e.Item.Width - 6, e.Item.Height - 1), 7)) using (var b = new SolidBrush(p.Accent)) e.Graphics.FillPath(b, path);
            }
            protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = !e.Item.Enabled ? p.Soft : e.Item.Selected ? p.OnAccent : p.Text; base.OnRenderItemText(e); }
            protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e)
            {
                var r = e.ImageRectangle; float s = r.Height, x = r.X + (r.Width - s) / 2;
                e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
                using (var pen = new Pen(e.Item.Selected ? p.OnAccent : p.Accent, Math.Max(1.6f, s / 9)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
                    e.Graphics.DrawLines(pen, new[] { new PointF(x + s * 0.2f, r.Y + s * 0.52f), new PointF(x + s * 0.42f, r.Y + s * 0.74f), new PointF(x + s * 0.8f, r.Y + s * 0.28f) });
            }
        }
    }

    /// <summary>What the rows of the page share: its colours, scale, direction and the picture behind them.</summary>
    sealed class Sheet
    {
        public Palette Colors; public float K; public bool Rtl; public Font Font, Bold; public Bitmap Back;
        public int Px(float n) { return (int)Math.Round(n * K); }

        /// <summary>Starts drawing a control: the glass behind it first.</summary>
        public Graphics Begin(Control c, PaintEventArgs e)
        {
            var g = e.Graphics;
            if (Back != null) g.DrawImage(Back, new Rectangle(0, 0, c.Width, c.Height), c.Bounds, GraphicsUnit.Pixel);
            g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            return g;
        }
        /// <summary>A place in a control, given from the side where reading starts.</summary>
        public Rectangle At(Control c, int x, int y, int w, int h) { return new Rectangle(Rtl ? c.Width - x - w : x, y, w, h); }

        const TextFormatFlags Base = TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding | TextFormatFlags.WordBreak;
        TextFormatFlags Flags(bool end) { return Base | (Rtl ? TextFormatFlags.RightToLeft : 0) | (Rtl != end ? TextFormatFlags.Right : TextFormatFlags.Left); }
        public Size Measure(string s, int width, Font f = null) { return TextRenderer.MeasureText(s, f ?? Font, new Size(width, 10000), Flags(false)); }
        public void Write(Graphics g, string s, Rectangle r, Color c, Font f = null, bool end = false, bool centre = false)
        {
            int h = Measure(s, r.Width, f).Height;     // several lines can't be centred by Windows itself
            r = new Rectangle(r.X, r.Y + Math.Max(0, (r.Height - h) / 2), r.Width, Math.Max(h, r.Height));
            TextRenderer.DrawText(g, s, f ?? Font, r, c, centre ? Base | TextFormatFlags.HorizontalCenter | (Rtl ? TextFormatFlags.RightToLeft : 0) : Flags(end));
        }
        public Color Ink(Control c) { return c.Enabled ? Colors.Text : Colors.Off; }
        public static void Fill(Graphics g, RectangleF r, float radius, Color c) { using (var p = Look.Round(r, radius)) using (var b = new SolidBrush(c)) g.FillPath(b, p); }
        public static void Outline(Graphics g, RectangleF r, float radius, Color c, float w) { using (var p = Look.Round(r, radius)) using (var pen = new Pen(c, w)) g.DrawPath(pen, p); }
        public void Focus(Graphics g, Control c, bool cues, float radius) { if (c.Focused && cues) Outline(g, new RectangleF(1.5f, 1.5f, c.Width - 3, c.Height - 3), radius, Colors.Accent, Math.Max(2, 2 * K)); }
    }

    interface IRow { int HeightFor(int width); }

    /// <summary>A text with a sliding switch. It stays a check box for the keyboard and for screen readers.</summary>
    sealed class Switch : CheckBox, IRow
    {
        readonly Sheet s; readonly Timer move = new Timer { Interval = 15 }; float at;
        public Switch(Sheet s, string text, bool on, Action<bool> set)
        {
            this.s = s; Text = text; Checked = on; at = on ? 1 : 0; Cursor = Cursors.Hand; AutoSize = false;
            CheckedChanged += (o, e) => { set(Checked); if (IsHandleCreated) move.Start(); else at = Checked ? 1 : 0; };
            move.Tick += (o, e) => { float to = Checked ? 1 : 0; at += (to - at) * 0.4f; if (Math.Abs(to - at) < 0.02f) { at = to; move.Stop(); } Invalidate(); };
        }
        int Track { get { return s.Px(50); } }
        public int HeightFor(int w) { return Math.Max(s.Px(42), s.Measure(Text, w - 3 * s.Px(14) - Track).Height + s.Px(14)); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = s.Begin(this, e); int pad = s.Px(14), h = s.Px(26);
            s.Write(g, Text, s.At(this, pad, 0, Width - 3 * pad - Track, Height), s.Ink(this));
            RectangleF r = s.At(this, Width - pad - Track, (Height - h) / 2, Track, h);
            Color on = s.Colors.Accent, off = s.Colors.Off; int M(int a, int b) { return (int)(b + (a - b) * at); }
            Sheet.Fill(g, r, h / 2f, Color.FromArgb(Enabled ? (int)(120 + 135 * at) : 70, M(on.R, off.R), M(on.G, off.G), M(on.B, off.B)));
            float gap = 2 * s.K, d = h - 2 * gap, kw = 30 * s.K, x = (s.Rtl ? 1 - at : at) * (Track - kw - 2 * gap);
            Sheet.Fill(g, new RectangleF(r.X + gap + x, r.Y + gap + s.K, kw, d), d / 2, Color.FromArgb(40, 0, 0, 0));
            Sheet.Fill(g, new RectangleF(r.X + gap + x, r.Y + gap, kw, d), d / 2, s.Colors.Plain ? s.Colors.OnAccent : Color.White);
            s.Focus(g, this, ShowFocusCues, s.Px(18));
        }
        protected override void Dispose(bool d) { if (d) move.Dispose(); base.Dispose(d); }
    }

    /// <summary>A text with the current choice beside it. A click, Space or the down arrow opens the list.</summary>
    sealed class Select : Button, IRow
    {
        readonly Sheet s; readonly string label; readonly string[] items; readonly Action<int> set; readonly ContextMenuStrip menu = new ContextMenuStrip(); int current;
        public Select(Sheet s, Texts t, string label, string[] items, int current, Action<int> set)
        {
            this.s = s; this.label = label; this.items = items; this.set = set; Cursor = Cursors.Hand;
            for (int i = 0; i < items.Length; i++) { int n = i; menu.Items.Add(new ToolStripMenuItem(items[i], null, (o, e) => { if (n != this.current) { Choose(n); set(n); } })); }
            s.Colors.Style(menu, t);
            Choose(current);
        }
        void Choose(int n)
        {
            current = n; Text = items[n]; AccessibleName = label + ": " + items[n];
            for (int i = 0; i < items.Length; i++) ((ToolStripMenuItem)menu.Items[i]).Checked = i == n;
            Invalidate();
        }
        int Arrow { get { return s.Px(16); } }
        bool TwoLines(int w) { return s.Measure(label, 10000).Width + items.Max(i => s.Measure(i, 10000).Width) > w - s.Px(14) * 3 - Arrow; }
        public int HeightFor(int w) { return TwoLines(w) ? s.Px(56) : s.Px(42); }

        protected override void OnClick(EventArgs e) { base.OnClick(e); menu.Show(this, new Point(s.Rtl ? menu.PreferredSize.Width + s.Px(8) : Width - menu.PreferredSize.Width - s.Px(8), Height - s.Px(4))); }
        protected override bool IsInputKey(Keys k) { return k == Keys.Down || base.IsInputKey(k); }
        protected override void OnKeyDown(KeyEventArgs e) { if (e.KeyCode == Keys.Down) { e.Handled = true; PerformClick(); } base.OnKeyDown(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = s.Begin(this, e); int pad = s.Px(14), w = Width - 2 * pad; bool two = TwoLines(Width);
            var value = Enabled && !s.Colors.Plain ? s.Colors.Soft : s.Ink(this);
            if (two)
            {
                s.Write(g, label, s.At(this, pad, s.Px(6), w - Arrow, s.Px(22)), s.Ink(this));
                s.Write(g, Text, s.At(this, pad, s.Px(29), w - Arrow, s.Px(20)), value);
            }
            else
            {
                s.Write(g, label, s.At(this, pad, 0, w, Height), s.Ink(this));
                s.Write(g, Text, s.At(this, pad, 0, w - Arrow, Height), value, end: true);
            }
            var r = s.At(this, Width - pad - s.Px(10), 0, s.Px(10), Height); float cx = r.X + r.Width / 2f, cy = Height / 2f, a = 3.4f * s.K;
            using (var pen = new Pen(value, 1.5f * s.K) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
                g.DrawLines(pen, new[] { new PointF(cx - a, cy - a / 2), new PointF(cx, cy + a / 2), new PointF(cx + a, cy - a / 2) });
            s.Focus(g, this, ShowFocusCues, s.Px(18));
        }
        protected override void Dispose(bool d) { if (d) menu.Dispose(); base.Dispose(d); }
    }

    /// <summary>A text, a number and a line to drag along. The arrow keys work too.</summary>
    sealed class Slider : Control, IRow
    {
        readonly Sheet s; readonly int min, max; readonly Action<int> set; int value;
        public Slider(Sheet s, string text, int min, int max, int value, Action<int> set)
        {
            this.s = s; this.min = min; this.max = max; this.value = value; this.set = set; Text = AccessibleName = text; TabStop = true; Cursor = Cursors.Hand; AccessibleRole = AccessibleRole.Slider;
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.Selectable | ControlStyles.ResizeRedraw, true);
        }
        public int HeightFor(int w) { return s.Px(62); }
        int Current { get { return value; } }
        int Side { get { return s.Px(14); } }
        int Knob { get { return s.Px(34); } }
        int Tall { get { return s.Px(22); } }
        void Change(int v)
        {
            v = Math.Max(min, Math.Min(max, v)); if (v == value) return;
            value = v; Invalidate(); set(v); AccessibilityNotifyClients(AccessibleEvents.ValueChange, -1);
        }
        void Drag(int x) { float f = (x - Side - Knob / 2f) / (Width - 2 * Side - Knob); Change((int)Math.Round(min + (s.Rtl ? 1 - f : f) * (max - min))); }
        protected override void OnMouseDown(MouseEventArgs e) { Focus(); if (e.Button == MouseButtons.Left) Drag(e.X); base.OnMouseDown(e); }
        protected override void OnMouseMove(MouseEventArgs e) { if (e.Button == MouseButtons.Left) Drag(e.X); base.OnMouseMove(e); }
        protected override bool IsInputKey(Keys k) { return k == Keys.Left || k == Keys.Right || k == Keys.Up || k == Keys.Down || base.IsInputKey(k); }
        protected override void OnKeyDown(KeyEventArgs e)
        {
            int side = s.Rtl ? -1 : 1, d = e.KeyCode == Keys.Up ? 1 : e.KeyCode == Keys.Down ? -1 : e.KeyCode == Keys.Right ? side : e.KeyCode == Keys.Left ? -side : 0;
            if (d != 0) { e.Handled = true; Change(value + d); }
            base.OnKeyDown(e);
        }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = s.Begin(this, e); int w = Width - 2 * Side, cy = s.Px(44), th = s.Px(5);
            s.Write(g, Text, s.At(this, Side, s.Px(6), w - s.Px(36), s.Px(22)), s.Ink(this));
            s.Write(g, value.ToString(), s.At(this, Side + w - s.Px(32), s.Px(6), s.Px(32), s.Px(22)), Enabled ? s.Colors.Soft : s.Colors.Off, end: true);
            float at = (w - Knob) * (value - min) / (float)(max - min);
            Sheet.Fill(g, s.At(this, Side, cy - th / 2, w, th), th / 2f, Color.FromArgb(110, s.Colors.Off));
            if (at > 1) Sheet.Fill(g, s.At(this, Side, cy - th / 2, (int)at + Knob / 2, th), th / 2f, Enabled ? s.Colors.Accent : s.Colors.Off);
            RectangleF k = s.At(this, Side + (int)at, cy - Tall / 2, Knob, Tall);
            Sheet.Fill(g, new RectangleF(k.X, k.Y + s.K, k.Width, k.Height), Tall / 2f, Color.FromArgb(46, 0, 0, 0));
            Sheet.Fill(g, new RectangleF(k.X + 0.5f, k.Y + 0.5f, k.Width - 1, k.Height - 1), (Tall - 1) / 2f, s.Colors.Plain ? s.Colors.Accent : Color.White);
            s.Focus(g, this, ShowFocusCues, s.Px(18));
        }
        protected override AccessibleObject CreateAccessibilityInstance() { return new Spoken(this); }
        sealed class Spoken : ControlAccessibleObject { readonly Slider c; public Spoken(Slider c) : base(c) { this.c = c; } public override string Value { get { return c.Current.ToString(); } set { if (int.TryParse(value, out var v)) c.Change(v); } } }
    }

    /// <summary>A line of small text.</summary>
    sealed class Note : Control, IRow
    {
        readonly Sheet s; readonly string longest; Color color;
        public Note(Sheet s, params string[] texts)
        {
            this.s = s; color = s.Colors.Soft; longest = texts.OrderBy(x => x.Length).Last(); Text = texts[0]; AccessibleRole = AccessibleRole.StaticText; TabStop = false;
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true); SetStyle(ControlStyles.Selectable, false);
        }
        public void Say(string text, bool error) { Text = text; color = error ? s.Colors.Error : s.Colors.Soft; Invalidate(); }
        public int HeightFor(int w) { return s.Measure(longest, w - s.Px(28)).Height + s.Px(12); }
        protected override void OnPaint(PaintEventArgs e) { var g = s.Begin(this, e); s.Write(g, Text, s.At(this, s.Px(14), 0, Width - s.Px(28), Height - s.Px(4)), color); }
    }

    /// <summary>A round glass button with a text, or with a cross when it has none.</summary>
    sealed class Capsule : Button
    {
        readonly Sheet s; bool over;
        /// <summary>The button the page expects to be pressed.</summary>
        public bool Main;
        public Capsule(Sheet s, string text, string spoken, Action click) { this.s = s; Text = text; AccessibleName = spoken; Cursor = Cursors.Hand; Click += (o, e) => click(); }
        public Size Fit() { return Text == "" ? new Size(s.Px(32), s.Px(32)) : new Size(s.Measure(Text, 10000).Width + s.Px(32), s.Px(34)); }
        protected override void OnMouseEnter(EventArgs e) { over = true; base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { over = false; base.OnMouseLeave(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = s.Begin(this, e); var r = new RectangleF(0.5f, 0.5f, Width - 1, Height - 1); var p = s.Colors;
            Sheet.Fill(g, r, r.Height / 2, Main ? over ? ControlPaint.Light(p.Accent, 0.2f) : p.Accent : over && !p.Plain ? Color.FromArgb(p.Key.A * 2, p.Key) : p.Key); if (p.Plain) Sheet.Outline(g, r, r.Height / 2, p.Text, 1);
            if (Text != "") s.Write(g, Text, new Rectangle(0, 0, Width, Height), Main ? p.OnAccent : p.Text, centre: true);
            else using (var pen = new Pen(p.Text, 1.5f * s.K) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                {
                    float c = Width / 2f, a = Width * 0.16f; g.DrawLine(pen, c - a, c - a, c + a, c + a); g.DrawLine(pen, c - a, c + a, c + a, c - a);
                }
            if (Main) { if (Focused && ShowFocusCues) Sheet.Outline(g, new RectangleF(3.5f, 3.5f, Width - 7, Height - 7), (Height - 7) / 2f, p.OnAccent, 1.5f * s.K); }
            else s.Focus(g, this, ShowFocusCues, (Height - 3) / 2f);
        }
    }
}
