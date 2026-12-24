// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>
    /// A page made of glass: a title, a close button and cards. Any empty place drags it, and Escape closes it.
    /// The glass shows a blurred picture of the screen taken just before the page opens.
    /// </summary>
    abstract class GlassForm : Form
    {
        protected const int Side = 20, Head = 66, Corner = 30;
        protected readonly Sheet sheet;
        protected readonly Rectangle Area;
        protected readonly List<Rectangle> cards = new List<Rectangle>(); protected readonly List<int[]> lines = new List<int[]>();
        protected readonly Capsule CloseButton;
        protected Size full;   // Windows cuts a window that is larger than the screen, so the wanted size is kept here
        readonly Texts texts; readonly Backdrop behind; Lens lens; ShadowLayer shadow;

        /// <param name="before">The page this one replaces, so that it stays where it was and is not in the new picture.</param>
        protected GlassForm(Texts t, string title, GlassForm before)
        {
            texts = t;
            Area = Screen.FromPoint(before != null ? before.Center : Cursor.Position).WorkingArea;
            AutoScaleMode = AutoScaleMode.None; FormBorderStyle = FormBorderStyle.None; MaximizeBox = false; StartPosition = FormStartPosition.Manual; DoubleBuffered = true; KeyPreview = true;
            Text = title;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }   // a plain window icon is fine if the file can't be read

            sheet = new Sheet { Colors = Palette.Now(), Rtl = t.Rtl };
            BackColor = sheet.Colors.Menu; ForeColor = sheet.Colors.Text;
            if (before != null) behind = before.behind;
            else if (!sheet.Colors.Plain) { var b = new Backdrop(); if (b.Grab(SystemInformation.VirtualScreen, 2, 4, 2)) behind = b; }
            SetScale(Native.ScaleAt(Area.X + Area.Width / 2, Area.Y + Area.Height / 2));
            CancelButton = CloseButton = new Capsule(sheet, "", "×", Close); Controls.Add(CloseButton);
        }

        Point Center { get { return new Point(Left + Width / 2, Top + Height / 2); } }

        protected virtual void SetScale(float k)
        {
            sheet.K = k; sheet.Font?.Dispose(); sheet.Bold?.Dispose();
            sheet.Font = new Font(texts.Font, 13.5f * k, GraphicsUnit.Pixel); sheet.Bold = Look.Medium(texts, 18f * k);
        }

        /// <summary>Makes the page smaller on a screen it doesn't fit, instead of losing the last rows.</summary>
        protected void FitScreen(Action arrange)
        {
            for (int i = 0; i < 3 && (full.Height > Area.Height || full.Width > Area.Width); i++) { SetScale(sheet.K * 0.99f * Math.Min(Area.Height / (float)full.Height, Area.Width / (float)full.Width)); arrange(); }
        }

        /// <summary>Puts the page where the one before was, or in the middle of the screen.</summary>
        protected void Place(GlassForm before)
        {
            var at = before != null ? before.Location : new Point(Area.X + (Area.Width - Width) / 2, Area.Y + (Area.Height - Height) / 2);
            Location = new Point(Math.Max(Area.X, Math.Min(Area.Right - Width, at.X)), Math.Max(Area.Y, Math.Min(Area.Bottom - Height, at.Y)));
        }

        /// <summary>Sets the size of the page and gives it its shape.</summary>
        protected void Fix(Size size)
        {
            CloseButton.Size = CloseButton.Fit(); CloseButton.Location = new Point(sheet.Rtl ? sheet.Px(Side) : size.Width - sheet.Px(Side) - CloseButton.Width, (sheet.Px(Head) - CloseButton.Height) / 2);
            ClientSize = full = size;
            if (behind == null) return;
            // Windows cuts the window along this shape without smoothing; the glass is drawn a little inside it, over the picture, which hides the steps.
            using (var path = Look.Round(new RectangleF(-1, -1, full.Width + 2, full.Height + 2), sheet.Px(Corner))) { var old = Region; Region = new Region(path); old?.Dispose(); }
            lens = null; shadow?.Dispose(); shadow = null; if (Visible) Cast();
        }

        /// <summary>Draws what the page has besides its title, cards and controls.</summary>
        protected abstract void Draw(Graphics g);

        /// <summary>Paints the glass and the cards for the place where the page is now.</summary>
        protected void Compose()
        {
            int w = ClientSize.Width, h = ClientSize.Height; var p = sheet.Colors;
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
                sheet.Write(g, Text, new Rectangle(tx, 0, tw, sheet.Px(Head)), p.Text, sheet.Bold);
                Draw(g);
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
