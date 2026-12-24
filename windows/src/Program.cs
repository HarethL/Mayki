// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Mayki
{
    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            // The installer uses --quit. Opening Mayki again brings up the options of the one already running.
            using (var quit = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\Mayki.Quit"))
            using (var show = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\Mayki.Show"))
            using (var one = new Mutex(true, @"Local\Mayki", out var mine))
            {
                if (!mine) { (args.Contains("--quit") ? quit : show).Set(); return; }
                if (args.Contains("--quit")) return;
                Watcher.Trace = args.Contains("--trace");
                if (Watcher.Trace) Application.ThreadException += (s, e) => Console.Error.WriteLine(e.Exception);
                Application.EnableVisualStyles();
                Application.Run(new TrayApp(args.Contains("--demo"), args.Contains("--options"), args.Contains("--guide"), quit, show));
                GC.KeepAlive(one);
                if (Watcher.Trace) Console.Error.WriteLine("loop ended");
            }
        }
    }

    sealed class TrayApp : ApplicationContext
    {
        static readonly MicState[] DemoSteps = { MicState.Open, MicState.Muted, MicState.Muted, MicState.Unknown };
        const int DemoTalking = 2;

        readonly Settings settings = Settings.Load();
        readonly Overlay overlay;
        readonly HotkeyListener hotkey;
        readonly NotifyIcon tray = new NotifyIcon();
        readonly ContextMenuStrip menu = new ContextMenuStrip();
        readonly Control ui = new Control();
        readonly System.Windows.Forms.Timer raise = new System.Windows.Forms.Timer { Interval = 2000 }, demo = new System.Windows.Forms.Timer { Interval = 2500 };
        readonly Watcher watcher;
        Reading now = new Reading();
        int demoStep = -1;
        OptionsForm options;
        GuideForm guide; MicState guideState;

        public TrayApp(bool forceDemo, bool openOptions, bool openGuide, WaitHandle quit, WaitHandle show)
        {
            // Posted, because the click arrives inside a window that the next drawing replaces.
            overlay = new Overlay(() => Post(PressMic), () => Post(ShowOptions));
            hotkey = new HotkeyListener(PressMic);
            Listen(true);
            ui.CreateControl(); var _ = ui.Handle;
            menu.Opening += (s, e) => { Build(); e.Cancel = false; };
            tray.ContextMenuStrip = menu;
            tray.MouseClick += (s, e) => { if (e.Button == MouseButtons.Left) ShowOptions(); };
            raise.Tick += (s, e) => overlay.Raise(); raise.Start();
            demo.Tick += (s, e) => { if (++demoStep >= DemoSteps.Length) { demo.Stop(); demoStep = -1; } Render(); };
            SystemEvents.DisplaySettingsChanged += OnDisplay;
            Render();
            tray.Visible = true;

            watcher = new Watcher(r => Post(() => { now = r; Render(); options?.AppsChanged(); }), exe => { lock (settings) return settings.Ignored.Contains(exe); }, () => settings.TalkAlert);
            watcher.Start();
            ThreadPool.RegisterWaitForSingleObject(quit, (s, late) => Post(Quit), null, -1, true);
            ThreadPool.RegisterWaitForSingleObject(show, (s, late) => Post(ShowOptions), null, -1, false);

            if (openOptions) ShowOptions();
            if (forceDemo) Demo();
            // Once for everyone, also after an update from a version without the guide.
            if (openGuide || !settings.Welcomed && !openOptions && !forceDemo) ShowGuide();
        }

        void Post(Action a) { try { ui.BeginInvoke(a); } catch (InvalidOperationException) { } }
        void OnDisplay(object s, EventArgs e) { Post(Render); }
        void Demo() { demo.Stop(); demoStep = 0; Render(); demo.Start(); }

        void Render()
        {
            // While the options or the guide are open and no app uses the mic, show a sample so every change is visible at once.
            bool taught = demoStep < 0 && guide != null && now.State == MicState.Idle, sample = taught || demoStep < 0 && options != null && now.State == MicState.Idle;
            var s = demoStep >= 0 ? DemoSteps[demoStep] : taught ? guideState : sample ? (settings.When == 2 ? MicState.Muted : MicState.Open) : now.State;
            var app = demoStep >= 0 || sample ? settings.Text[T.DemoTag] : now.App;
            overlay.Show(s, demoStep >= 0 ? demoStep == DemoTalking && settings.TalkAlert : !sample && now.Talking, demoStep >= 0 || sample || now.CanPress, app, settings);
            var old = tray.Icon;
            tray.Icon = Look.Tray(sample ? MicState.Idle : s, settings.Colors);
            tray.Text = Look.TextOf(sample ? MicState.Idle : s, settings.Text);
            old?.Dispose();
        }

        void Changed() { settings.Save(); Render(); }

        ToolStripMenuItem Item(string text, bool on, Action click) { var i = new ToolStripMenuItem(text) { Checked = on }; i.Click += (s, e) => click(); return i; }

        void Build()
        {
            foreach (var i in menu.Items.Cast<ToolStripItem>().ToArray()) i.Dispose();
            menu.Items.Clear();
            var o = settings; var t = o.Text;
            menu.Items.Add(new ToolStripMenuItem(Look.TextOf(now.State, t) + (now.App == "" ? "" : " (" + now.App + ")")) { Enabled = false });
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(Item(t[T.Options], false, ShowOptions));
            menu.Items.Add(Item(t[T.Guide], false, ShowGuide));
            menu.Items.Add(Item(t[T.Border], o.Border, () => { o.Border = !o.Border; Changed(); ReopenOptions(); }));
            menu.Items.Add(Item(t[T.Badge], o.Badge, () => { o.Badge = !o.Badge; Changed(); ReopenOptions(); }));
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(Item(t[T.Quit], false, Quit));
            Palette.Now().Style(menu, t);
        }

        /// <summary>Shows the page afresh after a new language or a change made in the tray menu.</summary>
        void ReopenOptions() { var old = options; if (old == null) return; old.Hide(); ShowOptions(old); old.Close(); }

        bool Listen(bool on) { return hotkey.Set(on && settings.Shortcut ? settings.Keys : (Hotkey?)null); }

        /// <summary>The badge button and the shortcut. During a preview there is nothing to press.</summary>
        void PressMic() { if (Watcher.Trace) Console.Error.WriteLine("press clicked"); if (demoStep < 0 && now.CanPress) watcher.RequestPress(now.State); }

        void ShowOptions() { ShowOptions(null); }
        void ShowOptions(OptionsForm before)
        {
            if (options != null && before == null) { options.Activate(); return; }
            var page = options = new OptionsForm(settings, () => now.Apps, Changed, Listen, () => Post(ReopenOptions), Demo, () => watcher.RequestReport(x => Post(() => SaveReport(x + "shortcut: " + (settings.Shortcut ? settings.Keys + (Listen(true) ? "" : " (taken by another program)") : "off") + Environment.NewLine))), () => Post(ShowGuide), before);
            page.FormClosed += (s, e) => { if (options != page) return; options = null; Listen(true); Render(); };
            options.Show();
            options.Activate();
            Render();
        }

        void ShowGuide()
        {
            if (guide != null) { guide.Activate(); return; }
            // It takes the place of the options page, whose picture of the screen it goes on using.
            var old = options;
            settings.Welcomed = true; settings.Save();
            var page = guide = new GuideForm(settings, s => { guideState = s; Render(); }, old);
            page.FormClosed += (s, e) => { guide = null; Render(); };
            page.Show(); page.Activate();
            old?.Close();    // last, so that Windows doesn't hand the keyboard to another program in between
            Render();
        }

        static void SaveReport(string text)
        {
            try
            {
                var f = Path.Combine(Path.GetTempPath(), "Mayki-report.txt");
                File.WriteAllText(f, text, Encoding.UTF8);
                Process.Start(new ProcessStartInfo("notepad.exe", "\"" + f + "\"") { UseShellExecute = true });
            }
            catch (Exception x) { MessageBox.Show(x.Message, "Mayki"); }
        }

        void Quit()
        {
            SystemEvents.DisplaySettingsChanged -= OnDisplay;
            options?.Close(); guide?.Close(); hotkey.Set(null); hotkey.DestroyHandle(); watcher.Stop(); raise.Stop(); demo.Stop(); overlay.Dispose(); tray.Visible = false; tray.Dispose();
            ExitThread();
        }
    }
}
