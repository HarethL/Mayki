// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;

namespace Mayki
{
    /// <summary>A picture of a part of the screen, 0xAARRGGBB, made smaller by Scale. X and Y say where it starts on the screen.</summary>
    public sealed class Picture
    {
        public int[] P; public int W, H; public float Scale = 1, X, Y;

        /// <summary>The colour at a place on the screen, blended from the four nearest pixels.</summary>
        public void At(float sx, float sy, out float R, out float G, out float B)
        {
            float x = (sx - X) / Scale - 0.5f, y = (sy - Y) / Scale - 0.5f;
            x = Math.Max(0, Math.Min(W - 1.001f, x)); y = Math.Max(0, Math.Min(H - 1.001f, y));
            int i = (int)x, j = (int)y, i2 = Math.Min(W - 1, i + 1), j2 = Math.Min(H - 1, j + 1); float u = x - i, v = y - j;
            int a = P[j * W + i], b = P[j * W + i2], c = P[j2 * W + i], d = P[j2 * W + i2];
            float A = (1 - u) * (1 - v), Q = u * (1 - v), C = (1 - u) * v, D = u * v;
            R = (a >> 16 & 255) * A + (b >> 16 & 255) * Q + (c >> 16 & 255) * C + (d >> 16 & 255) * D;
            G = (a >> 8 & 255) * A + (b >> 8 & 255) * Q + (c >> 8 & 255) * C + (d >> 8 & 255) * D;
            B = (a & 255) * A + (b & 255) * Q + (c & 255) * C + (d & 255) * D;
        }

        /// <summary>A smaller, blurred copy.</summary>
        public Picture Soften(int factor, int radius)
        {
            int w = Math.Max(1, W / factor), h = Math.Max(1, H / factor); var o = new int[w * h];
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    int R = 0, G = 0, B = 0;
                    for (int j = 0; j < factor; j++) for (int i = 0; i < factor; i++) { int c = P[Math.Min(H - 1, y * factor + j) * W + Math.Min(W - 1, x * factor + i)]; R += c >> 16 & 255; G += c >> 8 & 255; B += c & 255; }
                    int n = factor * factor; o[y * w + x] = 255 << 24 | R / n << 16 | G / n << 8 | B / n;
                }
            Glass.Blur(o, w, h, radius);
            return new Picture { P = o, W = w, H = h, Scale = Scale * factor, X = X, Y = Y };
        }

        /// <summary>Average brightness, 0 to 255.</summary>
        public float Light()
        {
            float sum = 0; foreach (int c in P) sum += 0.3f * (c >> 16 & 255) + 0.59f * (c >> 8 & 255) + 0.11f * (c & 255);
            return sum / P.Length;
        }
    }

    /// <summary>
    /// A piece of neutral glass with round corners. It softens what is behind it, bends it at the rim, and is itself light or dark.
    /// The shape is worked out once; drawing it again over a new background is quick. Works on plain arrays, so it can be tested.
    /// </summary>
    public sealed class Lens
    {
        struct Rim { public int At; public float Cover, Shade, Sx, Sy, Crisp, Light, Glow, Line; }
        readonly int w, h; readonly bool[] inside; readonly List<Rim> rim = new List<Rim>();

        /// <param name="m">Space around the glass for its shadow; none when 0.</param>
        /// <param name="r">Radius of the corners.</param>
        /// <param name="bevel">Width of the rim that bends the background.</param>
        public Lens(int w, int h, int m, float r, float bevel, float k)
        {
            this.w = w; this.h = h; inside = new bool[w * h];
            float hw = w / 2f - m, hh = h / 2f - m; r = Math.Min(r, Math.Min(hw, hh)); bevel = Math.Min(bevel, r);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    float px = x + 0.5f - w / 2f, py = y + 0.5f - h / 2f, d = Depth(px, py, hw, hh, r, out float nx, out float ny);
                    if (d > bevel + 1 && d > 9 * k) { inside[y * w + x] = true; continue; }
                    var p = new Rim { At = y * w + x, Cover = Clamp(d + 0.5f) };
                    if (m > 0 && p.Cover < 1)
                    {
                        float far = Math.Max(0, -Depth(px, py - 4 * k, hw, hh, r, out _, out _));
                        p.Shade = (float)(Math.Exp(-Sq(far / (m * 0.42f))) + 0.5 * Math.Exp(-Sq(Math.Max(0, -d) / (1.1f * k))));
                        if (p.Cover <= 0 && p.Shade < 0.01f) continue;
                    }
                    float t = Clamp(1 - d / bevel), bend = 1 - (float)Math.Sqrt(1 - t * t), facing = -nx * 0.55f - ny * 0.83f;
                    p.Sx = -nx * bend * bevel * 1.5f; p.Sy = -ny * bend * bevel * 1.5f; p.Crisp = Math.Min(1, bend * 1.7f);
                    p.Light = Math.Max(0, 1 - Math.Abs(d - 0.8f * k) / (0.8f * k)) * (0.25f + 0.75f * (float)Math.Pow(Math.Abs(facing), 1.6) * (facing > 0 ? 1 : 0.8f));
                    p.Glow = 0.16f * (float)Math.Exp(-Sq((d - 3 * k) / (2.4f * k))) * Math.Max(0, facing);
                    p.Line = 0.13f * (float)Math.Exp(-Sq((d - 2.1f * k) / k)) * (1 - Math.Max(0, facing));
                    rim.Add(p);
                }
        }

        /// <param name="soft">What is behind, blurred; null when it can't be had, and then the glass is almost solid.</param>
        /// <param name="sharp">The same, hardly blurred, for the rim.</param>
        /// <param name="x">Where the bitmap is on the screen.</param>
        /// <param name="mix">How much of the background the glass hides.</param>
        /// <returns>Premultiplied pixels, shadow included.</returns>
        public int[] Draw(Picture soft, Picture sharp, int x, int y, bool dark, float mix)
        {
            var o = new int[w * h]; float b = Glass.Base(dark), keep = 1 - mix, add = b * mix, R, G, B;
            if (soft == null) { mix = Glass.Solid; keep = 1 - mix; add = b * mix + 128 * keep; }
            for (int j = 0, i = 0; j < h; j++)
                for (int q = 0; q < w; q++, i++)
                {
                    if (!inside[i]) continue;
                    if (soft == null) { int v = (int)add; o[i] = 255 << 24 | v << 16 | v << 8 | v; continue; }
                    soft.At(x + q + 0.5f, y + j + 0.5f, out R, out G, out B); Vivid(ref R, ref G, ref B);
                    o[i] = 255 << 24 | (int)(R * keep + add) << 16 | (int)(G * keep + add) << 8 | (int)(B * keep + add);
                }
            float depth = dark ? 0.15f : 0.09f;
            foreach (var p in rim)
            {
                float shade = p.Shade * depth * (1 - p.Cover); int alpha = (int)((p.Cover + shade) * 255 + 0.5f);
                if (p.Cover <= 0) { o[p.At] = alpha << 24; continue; }
                if (soft == null) R = G = B = add;
                else
                {
                    float px = x + p.At % w + 0.5f, py = y + p.At / w + 0.5f, m = mix * (1 - 0.45f * p.Crisp);
                    soft.At(px + p.Sx, py + p.Sy, out R, out G, out B);
                    if (p.Crisp > 0.01f)
                    {
                        // The rim splits colours a little, as real glass does.
                        sharp.At(px + p.Sx * 0.93f, py + p.Sy * 0.93f, out float r, out _, out _); sharp.At(px + p.Sx, py + p.Sy, out _, out float g, out _); sharp.At(px + p.Sx * 1.07f, py + p.Sy * 1.07f, out _, out _, out float c);
                        R += (r - R) * p.Crisp; G += (g - G) * p.Crisp; B += (c - B) * p.Crisp;
                    }
                    Vivid(ref R, ref G, ref B);
                    R = R * (1 - m) + b * m; G = G * (1 - m) + b * m; B = B * (1 - m) + b * m;
                }
                float light = Math.Max(p.Glow, p.Light * (dark ? 0.62f : 0.95f)), line = dark ? 1 : 1 - p.Line;
                R = (R + (255 - R) * light) * line; G = (G + (255 - G) * light) * line; B = (B + (255 - B) * light) * line;
                o[p.At] = alpha << 24 | (int)(R * p.Cover) << 16 | (int)(G * p.Cover) << 8 | (int)(B * p.Cover);
            }
            return o;
        }

        /// <summary>Only the shadow, for a page that is a window of its own.</summary>
        public int[] Shadow(float depth)
        {
            var o = new int[w * h];
            foreach (var p in rim) if (p.Cover <= 0) o[p.At] = (int)(p.Shade * depth * 255) << 24;
            return o;
        }

        /// <summary>How far a point lies inside a rounded rectangle, and which way its edge faces.</summary>
        static float Depth(float x, float y, float hw, float hh, float r, out float nx, out float ny)
        {
            float qx = Math.Abs(x) - (hw - r), qy = Math.Abs(y) - (hh - r), ax = Math.Max(qx, 0), ay = Math.Max(qy, 0), l = (float)Math.Sqrt(ax * ax + ay * ay);
            if (l > 0) { nx = ax / l * Math.Sign(x); ny = ay / l * Math.Sign(y); } else if (qx > qy) { nx = Math.Sign(x); ny = 0; } else { nx = 0; ny = Math.Sign(y); }
            return r - l - Math.Min(Math.Max(qx, qy), 0);
        }
        static void Vivid(ref float R, ref float G, ref float B)
        {
            float g = 0.3f * R + 0.59f * G + 0.11f * B;
            R = Math.Max(0, Math.Min(255, g + (R - g) * 1.35f)); G = Math.Max(0, Math.Min(255, g + (G - g) * 1.35f)); B = Math.Max(0, Math.Min(255, g + (B - g) * 1.35f));
        }
        static float Sq(float v) { return v * v; }
        static float Clamp(float v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
    }

    public static class Glass
    {
        public const float Solid = 0.94f;
        public static float Base(bool dark) { return dark ? 27 : 253; }
        /// <summary>How much of the background the glass hides, so that its text stays readable over anything.</summary>
        public static float Mix(bool dark, bool page) { return dark ? page ? 0.72f : 0.66f : 0.62f; }
        /// <summary>Text on the glass: the main one and a quieter one.</summary>
        public static int Ink(bool dark, bool quiet) { return dark ? quiet ? 0xE4E4EA : 0xFFFFFF : quiet ? 0x3E3E48 : 0x17171B; }
        /// <summary>Small glass is light over a light background and dark over a dark one. The gap keeps it from flickering in between.</summary>
        public static bool IsDark(float light, bool before) { return light < (before ? 155 : 125); }

        /// <summary>Space around the badge for its shadow.</summary>
        public static int Margin(float k) { return (int)(26 * k); }

        /// <summary>
        /// A band along the screen edge: solid for its thickness, then a glow that fades out. The inner corners are round.
        /// </summary>
        public static int[] Edge(int x, int y, int w, int h, int screenW, int screenH, float t, int state)
        {
            float full = EdgeSize(t), r = full * 1.5f; int R = state >> 16 & 255, G = state >> 8 & 255, B = state & 255;
            var o = new int[w * h];
            for (int j = 0; j < h; j++)
                for (int i = 0; i < w; i++)
                {
                    float px = x + i + 0.5f, py = y + j + 0.5f, ex = Math.Min(px, screenW - px), ey = Math.Min(py, screenH - py), d = Math.Min(ex, ey);
                    if (ex < r && ey < r) d = r - (float)Math.Sqrt((r - ex) * (r - ex) + (r - ey) * (r - ey));
                    float a = d <= t ? Clamp(t - d + 0.5f) : 0, glow = Clamp(1 - (d - t) / (full - t));
                    a = 0.95f * Math.Max(a, 0.5f * glow * glow);
                    o[j * w + i] = (int)(a * 255) << 24 | (int)(R * a) << 16 | (int)(G * a) << 8 | (int)(B * a);
                }
            return o;
        }
        public static int EdgeSize(float t) { return (int)Math.Ceiling(t * 2.6f + 4); }

        /// <summary>Contrast ratio as WCAG defines it, 1 to 21.</summary>
        public static float Contrast(int a, int b)
        {
            float x = Luminance(a), y = Luminance(b);
            return (Math.Max(x, y) + 0.05f) / (Math.Min(x, y) + 0.05f);
        }
        static float Luminance(int c) { return 0.2126f * Linear(c >> 16 & 255) + 0.7152f * Linear(c >> 8 & 255) + 0.0722f * Linear(c & 255); }
        static float Linear(int v) { float s = v / 255f; return s <= 0.03928f ? s / 12.92f : (float)Math.Pow((s + 0.055f) / 1.055f, 2.4); }

        /// <summary>Three box blurs, which together look like a soft lens blur.</summary>
        public static void Blur(int[] p, int w, int h, int radius)
        {
            var t = new int[p.Length];
            for (int i = 0; i < 3; i++) { Box(p, t, w, h, radius, 1, w); Box(t, p, h, w, radius, w, 1); }
        }
        static void Box(int[] s, int[] o, int n, int lines, int r, int step, int next)
        {
            for (int l = 0; l < lines; l++)
            {
                int start = l * next, R = 0, G = 0, B = 0, size = 2 * r + 1;
                for (int i = -r; i <= r; i++) { int c = s[start + Math.Max(0, Math.Min(n - 1, i)) * step]; R += c >> 16 & 255; G += c >> 8 & 255; B += c & 255; }
                for (int i = 0; i < n; i++)
                {
                    o[start + i * step] = 255 << 24 | R / size << 16 | G / size << 8 | B / size;
                    int a = s[start + Math.Min(n - 1, i + r + 1) * step], z = s[start + Math.Max(0, i - r) * step];
                    R += (a >> 16 & 255) - (z >> 16 & 255); G += (a >> 8 & 255) - (z >> 8 & 255); B += (a & 255) - (z & 255);
                }
            }
        }

        static float Clamp(float v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
    }
}
