// Copyright (c) 2026 Harith Alammash
using System.Collections.Generic;

namespace Mayki
{
    /// <summary>
    /// Meeting: its plain "Mute" button is about the mic. Recorder: it has no mute, so using the mic means it is open.
    /// Browser and Other: "Mute" may be about a video, so only a button that names the mic counts.
    /// </summary>
    public enum AppKind { Meeting, Browser, Recorder, Other }

    /// <summary>What we know about each app, by lower-case exe name.</summary>
    public static class Apps
    {
        public const string Teams = "ms-teams", Discord = "discord";

        static readonly Dictionary<string, string> Meeting = new Dictionary<string, string>
        {
            [Teams] = "Teams", ["teams"] = "Teams", ["zoom"] = "Zoom", ["slack"] = "Slack", [Discord] = "Discord",
            ["webex"] = "Webex", ["ciscocollabhost"] = "Webex", ["atmgr"] = "Webex", ["skype"] = "Skype",
            ["whatsapp"] = "WhatsApp", ["whatsapp.root"] = "WhatsApp", ["telegram"] = "Telegram",
            ["signal"] = "Signal", ["viber"] = "Viber", ["line"] = "LINE", ["wechat"] = "WeChat", ["weixin"] = "WeChat", ["messenger"] = "Messenger",
            ["ringcentral"] = "RingCentral", ["gotomeeting"] = "GoTo", ["goto"] = "GoTo", ["bluejeans"] = "BlueJeans", ["lark"] = "Lark", ["feishu"] = "Feishu",
            ["dingtalk"] = "DingTalk", ["wemeetapp"] = "Tencent Meeting", ["jitsi meet"] = "Jitsi Meet", ["element"] = "Element", ["mattermost"] = "Mattermost",
            ["rocket.chat"] = "Rocket.Chat", ["cliq"] = "Zoho Cliq", ["3cxdesktopapp"] = "3CX", ["ts3client_win64"] = "TeamSpeak", ["mumble"] = "Mumble",
        };
        static readonly Dictionary<string, string> Browser = new Dictionary<string, string>
        {
            ["chrome"] = "Chrome", ["msedge"] = "Edge", ["firefox"] = "Firefox", ["brave"] = "Brave", ["opera"] = "Opera", ["vivaldi"] = "Vivaldi", ["arc"] = "Arc", ["zen"] = "Zen", ["chromium"] = "Chromium",
        };
        static readonly Dictionary<string, string> Recorder = new Dictionary<string, string>
        {
            ["soundrec"] = "Sound Recorder", ["voicerecorder"] = "Sound Recorder", ["audacity"] = "Audacity",
        };

        public static AppKind KindOf(string exe) { return Meeting.ContainsKey(exe) ? AppKind.Meeting : Browser.ContainsKey(exe) ? AppKind.Browser : Recorder.ContainsKey(exe) ? AppKind.Recorder : AppKind.Other; }
        public static string Display(string exe) { return Meeting.TryGetValue(exe, out var a) || Browser.TryGetValue(exe, out a) || Recorder.TryGetValue(exe, out a) ? a : exe; }

        /// <summary>Finds the app that owns a process. Teams and others capture from a WebView2 child, so walk up to the host.</summary>
        public static string Owner(int pid, Dictionary<int, KeyValuePair<int, string>> procs)
        {
            string first = null;
            for (int hop = 0; hop < 8 && procs.TryGetValue(pid, out var p); hop++)
            {
                if (first == null) first = p.Value;
                if (p.Value != "msedgewebview2") return hop == 0 || p.Value != "explorer" && p.Value != "svchost" ? p.Value : first;
                pid = p.Key;
            }
            return first;
        }
    }
}
