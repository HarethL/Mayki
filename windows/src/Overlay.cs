// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>A badge: its glass, what is written on it, and where its buttons are.</summary>
    sealed class Pill : IDisposable
    {
        public Size Size; public float K; public Rectangle Press, Options;
        /// <summary>Draws the face, the texts and the buttons for light or dark glass.</summary>
        public Action<Graphics, bool> Ink;
        readonly Bitmap[] inks = new Bitmap[2]; Lens lens; bool dark = Palette.WindowsIsDark;
        public void Dispose() { foreach (var i in inks) i?.Dispose(); }

        /// <summary>The finished picture at a place on the screen. Without a background the glass is almost solid.</summary>
        public Bitmap Render(Backdrop back, Point at)
        {
            int w = Size.Width, h = Size.Height, m = Glass.Margin(K);
            if (back != null) dark = Glass.IsDark(back.Soft.Light(), dark);
            if (lens == null) lens = new Lens(w, h, m, h, (h - 2 * m) / 4f, K);
            var b = Backdrop.ToBitmap(lens.Draw(back?.Soft, back?.Sharp, at.X, at.Y, dark, Glass.Mix(dark, false)), w, h, PixelFormat.Format32bppPArgb);
            int n = dark ? 1 : 0;
            if (inks[n] == null) { inks[n] = new Bitmap(w, h, PixelFormat.Format32bppPArgb); using (var g = Look.Canvas(inks[n])) Ink(g, dark); }
            using (var g = Graphics.FromImage(b)) g.DrawImageUnscaled(inks[n], 0, 0);
            return b;
        }
    }

    static class Look
    {
        static readonly Color Green = Color.FromArgb(22, 163, 74), Red = Color.FromArgb(220, 38, 38), Blue = Color.FromArgb(0, 114, 178), Orange = Color.FromArgb(213, 94, 0);
        static readonly Color[] OpenColors = { Green, Red, Blue }, MutedColors = { Red, Green, Orange };

        public static Color ColorOf(MicState s, int colors)
        {
            return s == MicState.Open ? OpenColors[colors] : s == MicState.Muted ? MutedColors[colors]
                : s == MicState.Unknown && colors != 2 ? Color.FromArgb(194, 106, 5) : Color.FromArgb(100, 116, 139);
        }
        public static string TextOf(MicState s, Texts t) { return t[s == MicState.Open ? T.Open : s == MicState.Muted ? T.Muted : s == MicState.Unknown ? T.Unknown : T.Idle]; }

        /// <summary>A mic that may be open is shown under "only when open" too.</summary>
        public static bool Wanted(MicState s, int when) { return s != MicState.Idle && (when == 0 || when == 1 && s != MicState.Muted || when == 2 && s == MicState.Muted); }

        /// <summary>
        /// The Mayki face, drawn on its 64-unit grid. Eyes open: the mic is open. Closed: muted. One closed: unclear.
        /// Small sizes get bigger eyes and thicker lines. The eyes take the colour behind the face.
        /// </summary>
        public static void Mic(Graphics g, RectangleF r, Color face, Color behind, MicState s, bool fine = false)
        {
            bool small = r.Width <= 32;
            var before = g.Save();
            g.TranslateTransform(r.X, r.Y); g.ScaleTransform(r.Width / 64f, r.Height / 64f);
            using (var body = new SolidBrush(face)) using (var hole = new SolidBrush(behind))
            using (var stand = new Pen(face, fine ? 5 : small ? 7f : 5.5f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
            using (var lid = new Pen(behind, fine ? 5 : small ? 6f : 3.8f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
            using (var head = small ? Round(new RectangleF(13, 0, 38, 44), 19) : Round(new RectangleF(15, 3, 34, 42), 17))
            {
                g.FillPath(body, head);
                if (small)
                {
                    g.DrawBeziers(stand, new[] { P(4, 32), P(4, 46), P(15, 55), P(32, 55), P(49, 55), P(60, 46), P(60, 32) });
                    g.DrawLine(stand, 32, 55, 32, 64);
                }
                else
                {
                    g.DrawBeziers(stand, new[] { P(7, 31), P(7, 44), P(17, 52.5f), P(32, 52.5f), P(47, 52.5f), P(57, 44), P(57, 31) });
                    g.DrawLine(stand, 32, 53, 32, 61);
                }
                Eye(g, hole, lid, small ? 24 : 24.6f, small, s == MicState.Open || s == MicState.Unknown);
                Eye(g, hole, lid, small ? 40 : 39.4f, small, s == MicState.Open);
            }
            g.Restore(before);
        }

        static void Eye(Graphics g, Brush hole, Pen lid, float x, bool small, bool open)
        {
            if (open) { if (small) g.FillEllipse(hole, x - 5, 15.5f, 10, 15); else g.FillEllipse(hole, x - 4.2f, 18, 8.4f, 12); }
            else if (small) g.DrawLine(lid, x - 4.5f, 25, x + 4.5f, 25);
            else g.DrawBezier(lid, P(x - 4.6f, 24), P(x - 1.53f, 27.33f), P(x + 1.53f, 27.33f), P(x + 4.6f, 24));
        }

        static PointF P(float x, float y) { return new PointF(x, y); }

        public static GraphicsPath Round(RectangleF r, float rad)
        {
            var p = new GraphicsPath(); float d = rad * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure(); return p;
        }

        /// <summary>Lays out a badge: the face in a circle of the state's colour, a text, the app and up to two buttons.</summary>
        public static Pill Badge(MicState s, string text, string app, Settings o, float k, bool canPress, bool buttons)
        {
            var lang = o.Text; var state = ColorOf(s, o.Colors);
            var press = buttons && canPress && (s == MicState.Open || s == MicState.Muted) ? lang[s == MicState.Open ? T.DoMute : T.DoUnmute] : null;
            Func<int, int> px = n => (int)Math.Round(n * k);
            int m = Glass.Margin(k), pad = px(6), chip = px(32), h = chip + 2 * pad, tw, aw = 0, pw = 0;
            using (var font = Medium(lang, 14.5f * k)) using (var light = new Font(lang.Font, 14.5f * k, GraphicsUnit.Pixel)) using (var fmt = Line(lang)) using (var probe = new Bitmap(1, 1)) using (var g = Graphics.FromImage(probe))
            {
                Func<string, Font, int> width = (t, f) => (int)Math.Ceiling(g.MeasureString(t, f, 3000, fmt).Width);
                tw = width(text, font); if (!string.IsNullOrEmpty(app)) aw = width(app, light); if (press != null) pw = width(press, font) + px(22);
            }
            int textAt = pad + chip + px(6), appAt = textAt + tw + (aw > 0 ? px(3) : 0), end = appAt + aw, pressAt = end + px(8), gearAt = press != null ? pressAt + pw + px(4) : end + px(2), w = buttons ? gearAt + chip + pad : end + px(12);
            // Laid out from the left, then mirrored for right-to-left languages.
            Func<int, int, Rectangle> at = (x, width) => new Rectangle(m + (lang.Rtl ? w - x - width : x), m + pad, width, chip);

            var p = new Pill { K = k, Size = new Size(w + 2 * m, h + 2 * m) };
            if (press != null) p.Press = at(pressAt, pw);
            if (buttons) p.Options = at(gearAt, chip);
            p.Ink = (g, dark) =>
            {
                Color main = Color.FromArgb(255 << 24 | Glass.Ink(dark, false)), quiet = Color.FromArgb(255 << 24 | Glass.Ink(dark, true));
                using (var font = Medium(lang, 14.5f * k)) using (var light = new Font(lang.Font, 14.5f * k, GraphicsUnit.Pixel)) using (var fmt = Line(lang))
                using (var a = new SolidBrush(main)) using (var b = new SolidBrush(quiet)) using (var c = new SolidBrush(state)) using (var f = new SolidBrush(dark ? Color.FromArgb(44, 255, 255, 255) : Color.FromArgb(24, 23, 23, 27)))
                {
                    var r = at(pad, chip); float i = 20 * k; g.FillEllipse(c, r.X, r.Y, r.Width - 0.5f, r.Height - 0.5f);
                    Mic(g, new RectangleF(r.X + (chip - i) / 2, r.Y + (chip - i) / 2, i, i), Color.White, state, s, true);
                    Action<string, Font, Brush, Rectangle> write = (t, q, br, z) => { z.Inflate(px(2), 0); g.DrawString(t, q, br, z, fmt); };
                    write(text, font, a, at(textAt, tw));
                    if (aw > 0) write(app, light, b, at(appAt, aw));
                    if (press != null) { using (var shape = Round(p.Press, chip / 2f)) g.FillPath(f, shape); write(press, font, a, p.Press); }
                    if (buttons) Sliders(g, new RectangleF(p.Options.X + (chip - i) / 2, p.Options.Y + (chip - i) / 2, i, i), main);
                }
            };
            return p;
        }

        static StringFormat Line(Texts t) { return new StringFormat(StringFormatFlags.NoWrap | (t.Rtl ? StringFormatFlags.DirectionRightToLeft : 0)) { LineAlignment = StringAlignment.Center, Alignment = StringAlignment.Center }; }

        /// <summary>The font of a language, one step heavier than plain where Windows has that weight.</summary>
        public static Font Medium(Texts t, float px)
        {
            var f = new Font(t.Font + " Semibold", px, GraphicsUnit.Pixel);
            if (f.Name == t.Font + " Semibold") return f;
            f.Dispose(); return new Font(t.Font, px, GraphicsUnit.Pixel);
        }

        /// <summary>The options sign: two lines with a knob each.</summary>
        static void Sliders(Graphics g, RectangleF r, Color ink)
        {
            float u = r.Width / 24;
            using (var pen = new Pen(ink, 1.6f * u) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                foreach (var l in new[] { new[] { 8f, 14f }, new[] { 16f, 10f } })
                {
                    float y = r.Y + l[0] * u, c = r.X + l[1] * u, n = 2.6f * u;
                    g.DrawLine(pen, r.X + 4 * u, y, c - n, y); g.DrawLine(pen, c + n, y, r.X + 20 * u, y); g.DrawEllipse(pen, c - n, y - n, 2 * n, 2 * n);
                }
        }

        public static Graphics Canvas(Bitmap b) { var g = Graphics.FromImage(b); g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAlias; return g; }

        public static Icon Tray(MicState s, int colors)
        {
            using (var b = new Bitmap(32, 32, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(b)) using (var fill = new SolidBrush(ColorOf(s, colors)))
                {
                    g.SmoothingMode = SmoothingMode.AntiAlias; using (var tile = Round(new RectangleF(0, 0, 31.5f, 31.5f), 7.5f)) g.FillPath(fill, tile);
                    Mic(g, new RectangleF(2.6f, 2.6f, 26.9f, 26.9f), Color.White, ColorOf(s, colors), s);
                }
                var h = b.GetHicon();
                try { using (var t = Icon.FromHandle(h)) return (Icon)t.Clone(); } finally { Native.DestroyIcon(h); }
            }
        }
    }

    /// <summary>A picture on top of everything that never takes focus. Clicks go through it unless it has something to do on a click.</summary>
    class Layer : NativeWindow, IDisposable
    {
        protected Point At;
        /// <summary>True when screen capture leaves this window out, which Windows 10 before version 2004 can't do.</summary>
        protected readonly bool Hidden;

        public Layer(Point at, Size size, bool hideFromShare, bool takesClicks = false, IntPtr owner = default(IntPtr))
        {
            At = at; int style = owner == IntPtr.Zero ? Native.WS_EX : Native.WS_EX & ~8 /* only what belongs to no other window stays on top */;
            CreateHandle(new CreateParams { Caption = "Mayki", Style = Native.WS_POPUP, Parent = owner, ExStyle = takesClicks ? style & ~Native.WS_EX_TRANSPARENT : style, X = at.X, Y = at.Y, Width = size.Width, Height = size.Height });
            if (hideFromShare) Hidden = Native.SetWindowDisplayAffinity(Handle, 0x11);  // screen sharing and recording skip this window
        }
        public Layer(Bitmap b, Point at, bool hideFromShare) : this(at, b.Size, hideFromShare) { Put(b); Raise(); }

        protected void Put(Bitmap b)
        {
            IntPtr screen = Native.GetDC(IntPtr.Zero), dc = Native.CreateCompatibleDC(screen), bmp = b.GetHbitmap(Color.FromArgb(0)), old = Native.SelectObject(dc, bmp);
            try
            {
                var p = new Native.POINT { X = At.X, Y = At.Y }; var z = new Native.POINT(); var s = new Native.SIZE { W = b.Width, H = b.Height };
                var bl = new Native.BLEND { Alpha = 255, Format = 1 };
                Native.UpdateLayeredWindow(Handle, screen, ref p, ref s, dc, ref z, 0, ref bl, 2);
            }
            finally { Native.SelectObject(dc, old); Native.DeleteObject(bmp); Native.DeleteDC(dc); Native.ReleaseDC(IntPtr.Zero, screen); }
        }

        public void Raise() { Native.SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x1 | 0x2 | 0x10 | 0x40 | 0x200); }
        public virtual void Dispose() { DestroyHandle(); }
    }

    /// <summary>The glass badge. It follows what is behind it while it is hidden from screen capture; otherwise it would see itself.</summary>
    sealed class GlassLayer : Layer
    {
        readonly Pill pill; readonly Backdrop back = new Backdrop(); readonly Rectangle area;
        public GlassLayer(Pill p, Point at, bool hideFromShare) : base(at, p.Size, hideFromShare)
        {
            pill = p; area = new Rectangle(at, p.Size);
            if (!Refresh()) using (var b = pill.Render(null, At)) Put(b);
            Raise();
        }
        public bool Live { get { return Hidden; } }

        /// <returns>True when it was drawn again.</returns>
        public bool Refresh()
        {
            if (!Hidden || !back.Grab(area, 2, 2, Math.Max(1, (int)Math.Round(1.7f * pill.K)))) return false;
            using (var b = pill.Render(back, At)) Put(b);
            return true;
        }
        public override void Dispose() { pill.Dispose(); base.Dispose(); }
    }

    /// <summary>An almost invisible window over a button that the glass shows. It takes the click and lights up under the mouse.</summary>
    sealed class HitLayer : Layer
    {
        readonly Action click; readonly Size size; readonly float k; bool over;
        public HitLayer(Rectangle r, float k, bool hideFromShare, Action click) : base(r.Location, r.Size, hideFromShare, true) { this.click = click; this.k = k; size = r.Size; Draw(1); Raise(); }

        void Draw(int alpha)
        {
            // Windows sends clicks only where a layered window is not fully clear.
            using (var b = new Bitmap(size.Width, size.Height, PixelFormat.Format32bppPArgb))
            {
                using (var g = Look.Canvas(b)) using (var p = Look.Round(new RectangleF(0, 0, size.Width - 0.5f, size.Height - 0.5f), (size.Height - 1) / 2f)) using (var f = new SolidBrush(Color.FromArgb(alpha, 128, 128, 128))) g.FillPath(f, p);
                Put(b);
            }
        }

        protected override void WndProc(ref Message m)
        {
            const int SetCursor = 0x20, MouseActivate = 0x21, Move = 0x200, LeftUp = 0x202, Leave = 0x2A3, NoActivate = 3;
            switch (m.Msg)
            {
                case SetCursor: Cursor.Current = Cursors.Hand; m.Result = new IntPtr(1); return;
                case MouseActivate: m.Result = new IntPtr(NoActivate); return;     // the meeting keeps the keyboard
                case Move: if (!over) { over = true; Draw(46); Native.TrackLeave(Handle); } return;
                case Leave: over = false; Draw(1); return;
                case LeftUp: click(); return;
            }
            base.WndProc(ref m);
        }
    }

    /// <summary>The soft shadow around the options page. It belongs to that page and moves with it.</summary>
    sealed class ShadowLayer : Layer
    {
        readonly int margin;
        public ShadowLayer(IntPtr owner, Rectangle page, float r, float k, bool dark) : this(owner, page, r, k, dark, (int)(40 * k)) { }
        ShadowLayer(IntPtr owner, Rectangle page, float r, float k, bool dark, int m) : base(new Point(page.X - m, page.Y - m), new Size(page.Width + 2 * m, page.Height + 2 * m), false, false, owner)
        {
            margin = m; int w = page.Width + 2 * m, h = page.Height + 2 * m;
            var p = new Lens(w, h, m, r, 1, k).Shadow(dark ? 0.26f : 0.18f);
            using (var b = Backdrop.ToBitmap(p, w, h, PixelFormat.Format32bppPArgb)) Put(b);
            Native.SetWindowPos(Handle, IntPtr.Zero, 0, 0, 0, 0, 0x1 | 0x2 | 0x4 | 0x10 | 0x40);
        }
        public void Follow(Point page) { Native.SetWindowPos(Handle, IntPtr.Zero, page.X - margin, page.Y - margin, 0, 0, 0x1 | 0x4 | 0x10); }
    }

    sealed class Overlay : IDisposable
    {
        readonly List<Layer> layers = new List<Layer>();
        readonly Action press, options;
        readonly System.Windows.Forms.Timer follow = new System.Windows.Forms.Timer { Interval = Fast };
        const int Fast = 100, Slow = 400;
        int still;

        public Overlay(Action press, Action options) { this.press = press; this.options = options; follow.Tick += (s, e) => Follow(); }

        /// <summary>Redraws the glass when the picture behind it changed. Checks less often while nothing moves.</summary>
        void Follow()
        {
            bool any = false;
            foreach (var l in layers) if (l is GlassLayer g) any |= g.Refresh();
            still = any ? 0 : still + 1;
            follow.Interval = still < 20 ? Fast : Slow;
        }

        public void Show(MicState s, bool talking, bool canPress, string app, Settings o)
        {
            var old = layers.ToArray(); layers.Clear();
            bool wanted = Look.Wanted(s, o.When);
            if (wanted || talking)
                foreach (var sc in Screen.AllScreens)
                {
                    if (!o.AllScreens && !sc.Primary) continue;
                    var b = sc.Bounds; float k = Native.ScaleAt(b.X + b.Width / 2, b.Y + b.Height / 2), t = Math.Max(1, o.Thickness * k);
                    if (o.Border && wanted) Frame(b, t, Look.ColorOf(s, o.Colors).ToArgb(), o);
                    if (talking)
                    {
                        var p = Look.Badge(s, o.Text[T.Talking], null, o, k * 1.73f, canPress, o.Buttons);
                        Add(p, b.X + (b.Width - p.Size.Width) / 2, b.Y + b.Height / 5, o);
                    }
                    if (o.Badge && wanted)
                    {
                        var p = Look.Badge(s, Look.TextOf(s, o.Text), app, o, k, canPress, o.Buttons);
                        // The shadow may reach over the gap, so it is not counted.
                        var wa = sc.WorkingArea; int gap = (o.Border ? (int)t : 0) + (int)(9 * k) - Glass.Margin(k), w = p.Size.Width, h = p.Size.Height;
                        int x = o.Position.EndsWith("left") ? wa.X + gap : o.Position.EndsWith("right") ? wa.Right - w - gap : wa.X + (wa.Width - w) / 2;
                        Add(p, x, o.Position.StartsWith("bottom") ? wa.Bottom - h - gap : wa.Y + gap, o);
                    }
                }
            foreach (var l in old) l.Dispose();   // after the new ones are up, so there is no blink
            still = 0; follow.Interval = Fast; follow.Enabled = layers.Exists(l => l is GlassLayer g && g.Live);
        }

        void Add(Pill p, int x, int y, Settings o)
        {
            layers.Add(new GlassLayer(p, new Point(x, y), o.HideFromShare));
            foreach (var b in new[] { new { At = p.Press, Do = press }, new { At = p.Options, Do = options } })
                if (!b.At.IsEmpty) { var r = b.At; r.Offset(x, y); layers.Add(new HitLayer(r, p.K, o.HideFromShare, b.Do)); }
        }

        void Frame(Rectangle b, float t, int color, Settings o)
        {
            int n = Glass.EdgeSize(t);
            foreach (var r in new[] { new Rectangle(0, 0, b.Width, n), new Rectangle(0, b.Height - n, b.Width, n), new Rectangle(0, n, n, b.Height - 2 * n), new Rectangle(b.Width - n, n, n, b.Height - 2 * n) })
                using (var bmp = Backdrop.ToBitmap(Glass.Edge(r.X, r.Y, r.Width, r.Height, b.Width, b.Height, t, color & 0xFFFFFF), r.Width, r.Height, PixelFormat.Format32bppPArgb))
                    layers.Add(new Layer(bmp, new Point(b.X + r.X, b.Y + r.Y), o.HideFromShare));
        }

        public void Raise() { foreach (var l in layers) l.Raise(); }
        public void Dispose() { follow.Dispose(); foreach (var l in layers) l.Dispose(); layers.Clear(); }
    }
}
