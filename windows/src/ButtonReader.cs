// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using Interop.UIAutomationClient;

namespace Mayki
{
    /// <summary>Reads the mic button inside one app's windows through Windows' accessibility interface. Presses it only through Press.</summary>
    sealed class ButtonReader
    {
        const int NameId = 30005, AutoId = 30011, ControlType = 30003, Button = 50000, CheckBox = 50002, ToggleState = 30086;
        const int InvokePattern = 10000, TogglePattern = 10015, LegacyPattern = 10018;
        const int RescanMs = 5000, RetryMs = 1200, GraceMs = 1500;

        readonly IUIAutomation uia;
        readonly string exe;
        IUIAutomationElement cached;
        int lastScan = Environment.TickCount - RescanMs, lastSeen;
        MicState last = MicState.Unknown;

        public ButtonReader(IUIAutomation uia, string exe) { this.uia = uia; this.exe = exe; }
        public bool Found { get { return cached != null; } }

        public static IUIAutomation Create()
        {
            var u = (IUIAutomation)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("E22AD333-B25F-460C-83D0-0581107395C9")));
            // A frozen app must not freeze the indicator.
            try { if (u is IUIAutomation2 u2) { u2.ConnectionTimeout = 1500; u2.TransactionTimeout = 1500; } } catch (Exception) { }
            return u;
        }

        public MicState Read(List<IntPtr> windows)
        {
            int now = Environment.TickCount;
            var s = MicState.Unknown;
            if (cached != null)
            {
                try { s = Classify(cached, false); } catch (Exception) { }
                if (s == MicState.Unknown) { cached = null; lastScan = now - RetryMs; }
            }
            if (unchecked(now - lastScan) >= (cached != null ? RescanMs : RetryMs))
            {
                var found = Scan(windows, out var state);
                // A failed rescan does not throw away a button that still answers.
                if (found != null) { cached = found; s = state; }
                lastScan = Environment.TickCount;
            }
            if (s != MicState.Unknown) { last = s; lastSeen = now; return s; }
            // Apps rebuild their toolbar now and then. Hold the last answer briefly so the light does not flicker.
            return last != MicState.Unknown && unchecked(now - lastSeen) < GraceMs ? last : last = MicState.Unknown;
        }

        /// <summary>Presses the app's own mic button, so the app and the indicator can't disagree.</summary>
        /// <param name="seen">The state on screen when the person clicked. If it changed since, nothing is pressed.</param>
        /// <returns>What happened, for the log and the report.</returns>
        public string Press(MicState seen)
        {
            var e = cached;
            if (e == null) return "no button";
            if (seen != MicState.Open && seen != MicState.Muted || Classify(e, false) != seen) return "state changed, not pressed";
            if (e.CurrentIsEnabled == 0) return "button disabled";
            if (e.GetCurrentPattern(InvokePattern) is IUIAutomationInvokePattern i) { i.Invoke(); return "invoked"; }
            if (e.GetCurrentPattern(TogglePattern) is IUIAutomationTogglePattern t) { t.Toggle(); return "toggled"; }
            if (e.GetCurrentPattern(LegacyPattern) is IUIAutomationLegacyIAccessiblePattern l) { l.DoDefaultAction(); return "default action"; }
            return "button can't be pressed";
        }

        IUIAutomationElement Scan(List<IntPtr> windows, out MicState state)
        {
            IUIAutomationElement best = null; state = MicState.Unknown;
            foreach (var h in windows)
            {
                try
                {
                    var all = Buttons(h);
                    for (int i = 0; i < all.Length; i++)
                    {
                        var e = all.GetElement(i);
                        var s = Classify(e, true);
                        if (s == MicState.Unknown) continue;
                        if (best == null || s > state) { best = e; state = s; }
                        if (state == MicState.Open) return best;
                    }
                }
                catch (Exception) { }   // window closed or app busy; the next scan covers it
            }
            return best;
        }

        IUIAutomationElementArray Buttons(IntPtr h)
        {
            var req = uia.CreateCacheRequest();
            req.AddProperty(NameId); req.AddProperty(AutoId); req.AddProperty(ToggleState);
            var cond = uia.CreateOrCondition(uia.CreatePropertyCondition(ControlType, Button), uia.CreatePropertyCondition(ControlType, CheckBox));
            return uia.ElementFromHandle(h).FindAllBuildCache(TreeScope.TreeScope_Descendants, cond, req);
        }

        MicState Classify(IUIAutomationElement e, bool fromCache)
        {
            string name = fromCache ? e.CachedName : e.CurrentName, id = fromCache ? e.CachedAutomationId : e.CurrentAutomationId;
            bool? pressed = null;
            if (exe == Apps.Discord)
            {
                object v = fromCache ? e.GetCachedPropertyValue(ToggleState) : e.GetCurrentPropertyValue(ToggleState);
                if (v is int t) pressed = t == 1;
            }
            return MuteLabel.Classify(name, id, Apps.KindOf(exe) == AppKind.Meeting, pressed);
        }

        static readonly Regex Interesting = new Regex(@"mute|\bmi[ck]|audio|كتم|ميكروفون|مايك|micr|микроф|звук|stumm|silenc|mudo|sesi|sessiz|bisu|suara|خاموش|مائیک|म्यूट|माइक|静音|靜音|麦克风|麥克風|ミュート|マイク|음소거|마이크", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        /// <summary>For the diagnostic report: only buttons about the mic, and no window titles.</summary>
        public void Describe(List<IntPtr> windows, StringBuilder o)
        {
            foreach (var h in windows)
            {
                o.AppendLine("  window class=" + Native.ClassOf(h));
                try
                {
                    var all = Buttons(h);
                    o.AppendLine("    buttons=" + all.Length);
                    for (int i = 0; i < all.Length; i++)
                    {
                        var e = all.GetElement(i);
                        if (Interesting.IsMatch(e.CachedName ?? "") || Interesting.IsMatch(e.CachedAutomationId ?? ""))
                            o.AppendLine("    id=\"" + e.CachedAutomationId + "\" name=\"" + e.CachedName + "\" toggle=" + (object)e.GetCachedPropertyValue(ToggleState) + " -> " + Classify(e, true));
                    }
                }
                catch (Exception x) { o.AppendLine("    error: " + x.GetType().Name + " 0x" + x.HResult.ToString("X8")); }
            }
        }
    }
}
