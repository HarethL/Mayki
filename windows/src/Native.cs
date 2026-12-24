// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Mayki
{
    static class Native
    {
        public const int WS_POPUP = unchecked((int)0x80000000);
        public const int WS_EX_TRANSPARENT = 0x20;
        public const int WS_EX = 0x80000 | 0x20 | 0x8 | 0x80 | 0x08000000; // LAYERED, TRANSPARENT, TOPMOST, TOOLWINDOW, NOACTIVATE

        [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
        [StructLayout(LayoutKind.Sequential)] public struct SIZE { public int W, H; }
        [StructLayout(LayoutKind.Sequential, Pack = 1)] public struct BLEND { public byte Op, Flags, Alpha, Format; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct PROCESSENTRY32
        {
            public int Size, Usage, Pid; public IntPtr Heap; public int Module, Threads, Parent, Pri, Flags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string Exe;
        }

        [DllImport("user32.dll", SetLastError = true)] public static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, ref POINT p, ref SIZE s, IntPtr src, ref POINT sp, int key, ref BLEND b, int flags);
        [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
        [DllImport("gdi32.dll")] public static extern IntPtr CreateCompatibleDC(IntPtr dc);
        [DllImport("gdi32.dll")] public static extern bool DeleteDC(IntPtr dc);
        [DllImport("gdi32.dll")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
        [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr o);
        [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, int mods, int vk);
        [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
        [DllImport("gdi32.dll")] public static extern int SetStretchBltMode(IntPtr dc, int mode);
        [DllImport("gdi32.dll")] public static extern bool StretchBlt(IntPtr d, int x, int y, int w, int h, IntPtr s, int sx, int sy, int sw, int sh, int op);
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
        [StructLayout(LayoutKind.Sequential)] struct TRACK { public int Size, Flags; public IntPtr H; public int Hover; }
        [DllImport("user32.dll")] static extern bool TrackMouseEvent(ref TRACK t);
        public static void TrackLeave(IntPtr h) { var t = new TRACK { Size = Marshal.SizeOf(typeof(TRACK)), Flags = 2, H = h }; TrackMouseEvent(ref t); }
        /// <summary>Round corners, on Windows 11. Windows 10 keeps them square.</summary>
        public static void RoundCorners(IntPtr h) { int v = 2; try { DwmSetWindowAttribute(h, 33, ref v, 4); } catch (Exception) { } }
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, int flags);
        [DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr h, int a);
        [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(POINT p, int f);
        [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int t, out uint x, out uint y);
        delegate bool EnumProc(IntPtr h, IntPtr l);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
        [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr CreateToolhelp32Snapshot(int f, int pid);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "Process32FirstW")] static extern bool Process32First(IntPtr h, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "Process32NextW")] static extern bool Process32Next(IntPtr h, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);

        [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc p, IntPtr l);

        public static float ScaleAt(int x, int y)
        {
            try { return GetDpiForMonitor(MonitorFromPoint(new POINT { X = x, Y = y }, 2), 0, out var dx, out _) == 0 ? dx / 96f : 1f; }
            catch (Exception) { return 1f; }
        }

        public static string ClassOf(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }

        /// <summary>Visible, titled top-level windows with their process ids.</summary>
        public static List<KeyValuePair<IntPtr, int>> Windows()
        {
            var r = new List<KeyValuePair<IntPtr, int>>();
            EnumWindows((h, l) =>
            {
                if (IsWindowVisible(h) && GetWindowTextLength(h) > 0) 
                {
                    GetWindowThreadProcessId(h, out var pid);
                    // Store apps draw inside a frame owned by another process; the real owner is the child window.
                    if (ClassOf(h) == "ApplicationFrameWindow")
                    {
                        int frame = pid;
                        EnumChildWindows(h, (c, x) => { GetWindowThreadProcessId(c, out var p); if (p != frame) pid = p; return pid == frame; }, IntPtr.Zero);
                    }
                    r.Add(new KeyValuePair<IntPtr, int>(h, pid));
                }
                return true;
            }, IntPtr.Zero);
            return r;
        }

        /// <summary>pid to (parent pid, lower-case exe name without extension).</summary>
        public static Dictionary<int, KeyValuePair<int, string>> Processes()
        {
            var r = new Dictionary<int, KeyValuePair<int, string>>();
            var snap = CreateToolhelp32Snapshot(2, 0);
            if (snap == new IntPtr(-1)) return r;
            try
            {
                var e = new PROCESSENTRY32 { Size = Marshal.SizeOf(typeof(PROCESSENTRY32)) };
                for (var ok = Process32First(snap, ref e); ok; ok = Process32Next(snap, ref e))
                {
                    var n = e.Exe.ToLowerInvariant();
                    r[e.Pid] = new KeyValuePair<int, string>(e.Parent, n.EndsWith(".exe") ? n.Substring(0, n.Length - 4) : n);
                }
            }
            finally { CloseHandle(snap); }
            return r;
        }
    }
}
