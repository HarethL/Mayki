// Copyright (c) 2026 Harith Alammash
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace Mayki
{
    /// <summary>
    /// A small copy of a part of the screen, and a blurred one, for the glass to show. They stay in memory, are replaced by the
    /// next ones and are never saved or sent. Mayki's own windows are not in them, because they are hidden from screen capture.
    /// </summary>
    sealed class Backdrop
    {
        public Picture Sharp, Soft;

        /// <param name="shrink">How much smaller the sharp copy is; the soft one is smaller again by more.</param>
        /// <returns>False when nothing behind the glass changed, so there is nothing to redraw.</returns>
        public bool Grab(Rectangle r, int shrink, int more, int blur)
        {
            int w = Math.Max(2, r.Width / shrink), h = Math.Max(2, r.Height / shrink);
            var now = new int[w * h];
            using (var b = new Bitmap(w, h, PixelFormat.Format32bppRgb))
            {
                using (var g = Graphics.FromImage(b))
                {
                    IntPtr screen = Native.GetDC(IntPtr.Zero), dc = g.GetHdc();
                    Native.SetStretchBltMode(dc, 4 /* average the pixels */);
                    bool ok = Native.StretchBlt(dc, 0, 0, w, h, screen, r.X, r.Y, r.Width, r.Height, 0x00CC0020);
                    g.ReleaseHdc(dc); Native.ReleaseDC(IntPtr.Zero, screen);
                    if (!ok) return false;
                }
                var d = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
                Marshal.Copy(d.Scan0, now, 0, now.Length); b.UnlockBits(d);
            }
            if (Sharp != null && Sharp.P.Length == now.Length && Same(Sharp.P, now)) return false;
            Sharp = new Picture { P = now, W = w, H = h, Scale = shrink, X = r.X, Y = r.Y };
            Soft = Sharp.Soften(more, blur);
            return true;
        }

        static bool Same(int[] a, int[] b) { for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false; return true; }

        public static Bitmap ToBitmap(int[] p, int w, int h, PixelFormat f)
        {
            var b = new Bitmap(w, h, f);
            var d = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, f);
            Marshal.Copy(p, 0, d.Scan0, p.Length); b.UnlockBits(d);
            return b;
        }
    }
}
