// Copyright (c) 2026 Harith Alammash
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>The welcome: four short steps, each with a picture. Opens once by itself, and later from the options or the menu.</summary>
    sealed class GuideForm : GlassForm
    {
        const int Wide = 460, Tall = 168, Steps = 4;
        static readonly T[] Titles = { T.GuideHello, T.GuideMute, T.GuideTalk, T.GuideOptions }, Lines = { T.GuideColors, T.GuideMuteText, T.GuideTalkText, T.GuideOptionsText };

        readonly Settings o; readonly Action<MicState> sample; readonly Capsule back, next, skip;
        Font big; Rectangle card, words, dots; int step;

        /// <param name="sample">Shows a state on the real border and badge. The alert is only in the picture, as the real one could cover this page.</param>
        public GuideForm(Settings o, Action<MicState> sample, GlassForm before) : base(o.Text, o.Text[T.Guide], before)
        {
            this.o = o; this.sample = sample; var t = o.Text;
            next = new Capsule(sheet, t[T.Next], t[T.Next], () => Go(step + 1)) { Main = true };
            back = new Capsule(sheet, t[T.Back], t[T.Back], () => Go(step - 1)); skip = new Capsule(sheet, t[T.Skip], t[T.Skip], Close);
            Controls.AddRange(new Control[] { next, back, skip }); AcceptButton = next;
            int tab = 0; foreach (var c in new Control[] { next, back, skip, CloseButton }) c.TabIndex = tab++;
            Arrange(); FitScreen(Arrange); Place(null); Go(0);
        }

        string Words(int n) { return o.Text[Lines[n]] + (n == 1 && o.Shortcut ? "\n" + string.Format(o.Text[T.GuideKeysText], o.Keys) : ""); }

        void Go(int n)
        {
            if (n < 0) return;
            if (n >= Steps) { Close(); return; }
            step = n; var t = o.Text;
            back.Visible = n > 0; skip.Visible = n == 0;
            next.Text = next.AccessibleName = t[n == Steps - 1 ? T.Start : T.Next]; next.AccessibleDescription = t[Titles[n]] + ". " + Words(n);
            PlaceNext();
            next.Select();
            sample(n == 1 || n == 2 ? MicState.Muted : MicState.Open);
            Compose();
        }

        void PlaceNext() { int side = sheet.Px(Side); next.Size = next.Fit(); next.Location = new Point(sheet.Rtl ? side : full.Width - side - next.Width, full.Height - sheet.Px(18) - next.Height); }

        int TitleHeight(int n, int width) { return sheet.Measure(o.Text[Titles[n]], width, big).Height + sheet.Px(8); }

        void Arrange()
        {
            big?.Dispose(); big = Look.Medium(o.Text, 23f * sheet.K);
            int side = sheet.Px(Side), w = sheet.Px(Wide), y = sheet.Px(Head), inner = w - 2 * sheet.Px(6), x = side + sheet.Px(6);
            card = new Rectangle(side, y, w, sheet.Px(Tall)); cards.Clear(); cards.Add(card); y = card.Bottom + sheet.Px(20);
            // Every step takes the room of the longest one, so the page and its buttons stay in place.
            words = new Rectangle(x, y, inner, Enumerable.Range(0, Steps).Max(n => TitleHeight(n, inner) + sheet.Measure(Words(n), inner).Height)); y = words.Bottom + sheet.Px(22);
            Fix(new Size(w + 2 * side, y + sheet.Px(34 + 18)));
            foreach (var b in new[] { back, skip }) { b.Size = b.Fit(); b.Location = new Point(sheet.Rtl ? full.Width - side - b.Width : side, y); }
            dots = new Rectangle(0, y, full.Width, back.Height); PlaceNext();
        }

        protected override void Draw(Graphics g)
        {
            var p = sheet.Colors; var t = o.Text;
            int under = words.Y + TitleHeight(step, words.Width);
            // One pixel high, because taller places centre their text.
            sheet.Write(g, t[Titles[step]], new Rectangle(words.X, words.Y, words.Width, 1), p.Text, big); sheet.Write(g, Words(step), new Rectangle(words.X, under, words.Width, 1), p.Soft);
            float d = 7 * sheet.K, gap = 8 * sheet.K, wide = 20 * sheet.K, x = (dots.Width - (Steps - 1) * (d + gap) - wide) / 2, y = dots.Y + (dots.Height - d) / 2;
            for (int i = 0; i < Steps; i++) { bool on = i == (sheet.Rtl ? Steps - 1 - step : step); Sheet.Fill(g, new RectangleF(x, y, on ? wide : d, d), d / 2, on ? p.Accent : Color.FromArgb(110, p.Off)); x += (on ? wide : d) + gap; }

            if (step == 0) Faces(g);
            else if (step == 1) { Badge(g, MicState.Muted, t[T.Muted], o.Shortcut ? 0.33f : 0.5f, b => b.Press); if (o.Shortcut) KeyCaps(g, card.Y + card.Height * 0.72f); }
            else if (step == 2) Badge(g, MicState.Muted, t[T.Talking], 0.5f, null);
            else { Badge(g, MicState.Open, t[T.Open], 0.33f, b => b.Options); Clock(g, card.Y + card.Height * 0.73f); }
        }

        /// <summary>The three faces with their meaning.</summary>
        void Faces(Graphics g)
        {
            var states = new[] { MicState.Open, MicState.Muted, MicState.Unknown }; int pad = sheet.Px(10), w = (card.Width - 2 * pad) / 3; float d = 64 * sheet.K, i = 40 * sheet.K;
            int words = states.Max(s => sheet.Measure(Look.TextOf(s, o.Text), w - sheet.Px(12)).Height); float y = card.Y + (card.Height - d - sheet.Px(12) - words) / 2f;
            for (int n = 0; n < 3; n++)
            {
                int x = card.X + pad + (sheet.Rtl ? 2 - n : n) * w; var c = Look.ColorOf(states[n], o.Colors);
                Sheet.Fill(g, new RectangleF(x + (w - d) / 2, y, d, d), d / 2, c);
                Look.Mic(g, new RectangleF(x + (w - i) / 2, y + (d - i) / 2, i, i), Color.White, c, states[n]);
                sheet.Write(g, Look.TextOf(states[n], o.Text), new Rectangle(x + sheet.Px(6), (int)(y + d) + sheet.Px(12), w - sheet.Px(12), 1), sheet.Colors.Text, centre: true);
            }
        }

        /// <summary>The badge as it looks on the screen, with a ring around the part the step is about.</summary>
        void Badge(Graphics g, MicState s, string words, float at, Func<Pill, Rectangle> ring)
        {
            float k = sheet.K * 1.1f; var pill = Look.Badge(s, words, "", o, k, true, true);
            float most = card.Width - 24 * sheet.K; if (pill.Size.Width - 2 * Glass.Margin(k) > most) { k *= most / (pill.Size.Width - 2 * Glass.Margin(k)); pill.Dispose(); pill = Look.Badge(s, words, "", o, k, true, true); }
            using (pill)
            {
                int m = Glass.Margin(k); var field = sheet.Colors.Field; bool dark = field.GetBrightness() < 0.5f;
                float x = card.X + (card.Width - pill.Size.Width) / 2, y = card.Y + card.Height * at - pill.Size.Height / 2f;
                var r = new RectangleF(x + m, y + m, pill.Size.Width - 2 * m, pill.Size.Height - 2 * m);
                Sheet.Fill(g, r, r.Height / 2, Color.FromArgb(255, field)); Sheet.Outline(g, r, r.Height / 2, sheet.Colors.Line, 1);
                using (var b = new Bitmap(pill.Size.Width, pill.Size.Height)) { using (var q = Look.Canvas(b)) pill.Ink(q, dark); g.DrawImage(b, new Rectangle((int)x, (int)y, b.Width, b.Height)); }
                if (ring == null) return;
                RectangleF z = ring(pill); z.Offset((int)x, (int)y); z.Inflate(2 * sheet.K, 2 * sheet.K);
                Sheet.Outline(g, z, z.Height / 2, sheet.Colors.Accent, 2.5f * sheet.K);
            }
        }

        void KeyCaps(Graphics g, float middle)
        {
            var keys = o.Keys.ToString().Split('+'); int h = sheet.Px(32), gap = sheet.Px(6); var w = keys.Select(k => Math.Max(h, sheet.Measure(k, 1000).Width + sheet.Px(20))).ToArray();
            int x = card.X + (card.Width - w.Sum() - gap * (w.Length - 1)) / 2;
            for (int i = 0; i < keys.Length; i++)
            {
                var r = new RectangleF(x, middle - h / 2f, w[i], h); Sheet.Fill(g, r, 8 * sheet.K, sheet.Colors.Field); Sheet.Outline(g, r, 8 * sheet.K, sheet.Colors.Line, 1);
                sheet.Write(g, keys[i], Rectangle.Round(r), sheet.Colors.Text, centre: true); x += w[i] + gap;
            }
        }

        /// <summary>The corner of the taskbar: the face beside the clock.</summary>
        void Clock(Graphics g, float middle)
        {
            const string Time = "10:30"; float h = 38 * sheet.K, i = 22 * sheet.K, pad = 14 * sheet.K; int tw = sheet.Measure(Time, 1000).Width; float w = 3 * pad + i + tw, x = card.X + (card.Width - w) / 2;
            var bar = new RectangleF(x, middle - h / 2, w, h); Sheet.Fill(g, bar, 10 * sheet.K, sheet.Colors.Field); Sheet.Outline(g, bar, 10 * sheet.K, sheet.Colors.Line, 1);
            var c = Look.ColorOf(MicState.Open, o.Colors); var r = new RectangleF(sheet.Rtl ? x + w - pad - i : x + pad, middle - i / 2, i, i);
            Sheet.Fill(g, r, i * 0.24f, c); Look.Mic(g, RectangleF.Inflate(r, -i * 0.08f, -i * 0.08f), Color.White, c, MicState.Open);
            var z = RectangleF.Inflate(r, 4 * sheet.K, 4 * sheet.K); Sheet.Outline(g, z, 8 * sheet.K, sheet.Colors.Accent, 2.5f * sheet.K);
            sheet.Write(g, Time, new Rectangle((int)(sheet.Rtl ? x + pad : x + 2 * pad + i), (int)bar.Y, tw + 2, (int)h), sheet.Colors.Text, centre: true);
        }

        protected override bool ProcessCmdKey(ref Message m, Keys k)
        {
            if (k == System.Windows.Forms.Keys.Left || k == System.Windows.Forms.Keys.Right) { int n = step + ((k == System.Windows.Forms.Keys.Right) != sheet.Rtl ? 1 : -1); if (n < Steps) Go(n); return true; }
            return base.ProcessCmdKey(ref m, k);
        }
        protected override void Dispose(bool d) { base.Dispose(d); if (d) big?.Dispose(); }
    }
}
