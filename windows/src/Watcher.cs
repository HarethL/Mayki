// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading;
using Interop.UIAutomationClient;

namespace Mayki
{
    public sealed class Reading
    {
        public MicState State = MicState.Idle;
        public bool Talking, CanPress;
        public string Exe = "";
        public string App = "";
        public List<string> Apps = new List<string>();
        public bool SameAs(Reading o) { return o != null && State == o.State && Talking == o.Talking && CanPress == o.CanPress && App == o.App && Apps.SequenceEqual(o.Apps); }
    }

    /// <summary>Background loop that works out the mic state and reports changes.</summary>
    sealed class Watcher
    {
        const int PollMs = 300, MeterMs = 50, TeamsProbeMs = 4000;

        readonly Action<Reading> changed;
        readonly Func<string, bool> ignored;
        readonly Func<bool> talkAlert;
        readonly VoiceDetector voice = new VoiceDetector();
        bool talking;
        readonly Dictionary<string, ButtonReader> readers = new Dictionary<string, ButtonReader>();
        readonly AutoResetEvent wake = new AutoResetEvent(false);
        Dictionary<int, KeyValuePair<int, string>> procs = new Dictionary<int, KeyValuePair<int, string>>();
        int procsAt = Environment.TickCount - 100000, teamsProbeAt = Environment.TickCount - 100000;
        IUIAutomation uia;
        string uiaError;
        Action<string> reportTo;
        volatile bool stop;
        int pressSeen = -1;
        string lastPress = "none";

        public static bool Trace;

        public Watcher(Action<Reading> changed, Func<string, bool> ignored, Func<bool> talkAlert) { this.talkAlert = talkAlert; this.changed = changed; this.ignored = ignored; }

        public void Start()
        {
            var t = new Thread(Loop) { IsBackground = true, Name = "mic-watcher" };
            t.SetApartmentState(ApartmentState.MTA);
            t.Start();
        }
        public void Stop() { stop = true; wake.Set(); }
        /// <summary>Presses the mic button of the app on the badge.</summary>
        public void RequestPress(MicState seen) { Interlocked.Exchange(ref pressSeen, (int)seen); wake.Set(); }
        public void RequestReport(Action<string> done) { reportTo = done; wake.Set(); }

        void Loop()
        {
            try { uia = ButtonReader.Create(); } catch (Exception x) { uiaError = x.GetType().Name + ": " + x.Message; }
            Reading prev = null;
            while (!stop)
            {
                int seen = Interlocked.Exchange(ref pressSeen, -1);
                if (seen >= 0 && prev != null) Press(prev, (MicState)seen);
                Reading r;
                try { r = Read(); }
                catch (Exception x) { if (Trace) Console.Error.WriteLine(x); r = prev != null && prev.State != MicState.Idle ? new Reading { State = MicState.Unknown, App = prev.App } : new Reading(); }
                r.Talking = talking && r.State == MicState.Muted;
                if (!r.SameAs(prev)) { prev = r; changed(r); if (Trace) Console.Error.WriteLine(DateTime.Now.ToString("HH:mm:ss.f") + " " + r.State + " " + r.App); }

                var cb = Interlocked.Exchange(ref reportTo, null);
                if (cb != null) { string text; try { text = Report(r); } catch (Exception x) { text = x.ToString(); } cb(text); }
                Rest(r.State);
            }
        }

        void Press(Reading shown, MicState seen)
        {
            try
            {
                if (shown.State != seen || !shown.CanPress) lastPress = "not possible";
                else if (seen == MicState.Muted && CapturingApps().TryGetValue(shown.Exe, out var inWindows) && inWindows) { CoreAudio.UnmuteInWindows(); lastPress = "unmuted in Windows"; }
                else lastPress = readers.TryGetValue(shown.Exe, out var b) ? b.Press(seen) : "no button";
            }
            catch (Exception x) { lastPress = x.GetType().Name + " 0x" + x.HResult.ToString("X8"); }
            if (Trace) Console.Error.WriteLine("press from " + seen + ": " + lastPress);
            Thread.Sleep(120);     // give the app a moment to change its label
        }

        /// <summary>Waits for the next round, and while muted listens to the loudness meter meanwhile.</summary>
        void Rest(MicState state)
        {
            if (state != MicState.Muted || !talkAlert()) { voice.Reset(); talking = false; wake.WaitOne(PollMs); return; }
            try
            {
                using (var m = new CoreAudio.Meters())
                    for (int t = 0; t < PollMs; t += MeterMs)
                    {
                        if (wake.WaitOne(MeterMs)) return;
                        bool now = voice.Add(m.Peak(), MeterMs);
                        if (now != talking) { talking = now; return; }     // show it without waiting for the round to end
                    }
            }
            catch (Exception x) { if (Trace) Console.Error.WriteLine(x); talking = false; wake.WaitOne(PollMs); }
        }

        void RefreshProcesses(IEnumerable<int> needed)
        {
            int now = Environment.TickCount;
            if (unchecked(now - procsAt) < 5000 && needed.All(procs.ContainsKey)) return;
            procs = Native.Processes(); procsAt = now;
        }

        /// <summary>exe name to "every device it captures from is muted in Windows".</summary>
        Dictionary<string, bool> CapturingApps()
        {
            var uses = CoreAudio.ActiveCaptures();
            RefreshProcesses(uses.Select(u => u.Pid));
            var apps = new Dictionary<string, bool>();
            foreach (var u in uses)
            {
                var exe = Apps.Owner(u.Pid, procs);
                if (exe == null || ignored(exe)) continue;
                apps[exe] = apps.TryGetValue(exe, out var m) ? m && u.DeviceMuted : u.DeviceMuted;
            }
            return apps;
        }

        static readonly HashSet<string> Shell = new HashSet<string> { "explorer", "svchost", "services", "cmd", "powershell", "sihost", "runtimebroker" };

        List<IntPtr> WindowsOf(string exe)
        {
            var all = Native.Windows();
            var mine = all.Where(w => procs.TryGetValue(w.Value, out var p) && p.Value == exe).Select(w => w.Key).ToList();
            if (mine.Count > 0) return mine;
            // The mic can sit in a helper process without windows. Use the windows of the program that started it.
            var parents = new HashSet<int>(procs.Values.Where(p => p.Value == exe).Select(p => p.Key));
            parents.RemoveWhere(id => !procs.TryGetValue(id, out var p) || Shell.Contains(p.Value));
            return all.Where(w => parents.Contains(w.Value)).Select(w => w.Key).ToList();
        }

        Reading Read()
        {
            var capturing = CapturingApps();
            var toCheck = new HashSet<string>(capturing.Keys);
            // Stay with a call whose button is still there even if the app let go of the mic while muted.
            foreach (var kv in readers) if (kv.Value.Found && !ignored(kv.Key)) toCheck.Add(kv.Key);
            // Someone who joins Teams muted may not capture at all. A second Teams window hints at a meeting.
            int now = Environment.TickCount;
            if (!toCheck.Contains(Apps.Teams) && !ignored(Apps.Teams) && unchecked(now - teamsProbeAt) >= TeamsProbeMs)
            {
                teamsProbeAt = now;
                RefreshProcesses(new int[0]);
                if (WindowsOf(Apps.Teams).Count > 1) toCheck.Add(Apps.Teams);
            }

            var r = new Reading();
            foreach (var exe in toCheck.OrderBy(x => x))
            {
                bool isCapturing = capturing.TryGetValue(exe, out var deviceMuted);
                var s = StateOf(exe, isCapturing, deviceMuted);
                if (s == MicState.Idle) { readers.Remove(exe); continue; }
                r.Apps.Add(exe);
                if (s > r.State)
                {
                    r.State = s; r.App = Apps.Display(exe); r.Exe = exe;
                    r.CanPress = s != MicState.Unknown && (isCapturing && deviceMuted || readers.TryGetValue(exe, out var b) && b.Found);
                }
            }
            return r;
        }

        MicState StateOf(string exe, bool capturing, bool deviceMuted)
        {
            if (capturing && deviceMuted) return MicState.Muted;
            if (Apps.KindOf(exe) == AppKind.Recorder) return MicState.Open;
            if (uia == null) return capturing ? MicState.Unknown : MicState.Idle;
            if (!readers.TryGetValue(exe, out var b)) readers[exe] = b = new ButtonReader(uia, exe);
            var s = b.Read(WindowsOf(exe));
            return s == MicState.Unknown && !capturing ? MicState.Idle : s;
        }

        string Report(Reading r)
        {
            var o = new StringBuilder();
            o.AppendLine("Mayki " + typeof(Watcher).Assembly.GetName().Version + "  " + Environment.OSVersion.VersionString + "  UI=" + System.Globalization.CultureInfo.InstalledUICulture.Name);
            o.AppendLine("state=" + r.State + " app=" + r.App + (uiaError != null ? " uia=" + uiaError : ""));
            var cap = CapturingApps();
            o.AppendLine("capturing: " + (cap.Count == 0 ? "none" : string.Join(", ", cap.Select(c => c.Key + (c.Value ? " (muted in Windows)" : "")))));
            float loudest = 0;
            using (var m = new CoreAudio.Meters()) for (int i = 0; i < 20; i++) { loudest = Math.Max(loudest, m.Peak()); Thread.Sleep(MeterMs); }
            o.AppendLine("last press: " + lastPress);
            o.AppendLine("loudest in 1 s: " + loudest.ToString("0.000", System.Globalization.CultureInfo.InvariantCulture));
            procs = Native.Processes();
            var names = new HashSet<string>(cap.Keys);
            foreach (var p in procs.Values) if (Apps.KindOf(p.Value) == AppKind.Meeting) names.Add(p.Value);
            if (uia != null) foreach (var exe in names.OrderBy(x => x)) { o.AppendLine(exe + ":"); new ButtonReader(uia, exe).Describe(WindowsOf(exe), o); }
            return o.ToString();
        }
    }
}
