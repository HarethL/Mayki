// Copyright (c) 2026 Harith Alammash
using System.Text;
using System.Text.RegularExpressions;

namespace Mayki
{
    /// <summary>Ordered: with several apps the highest wins, so an open mic always shows and a doubt never shows as muted.</summary>
    public enum MicState { Idle, Muted, Unknown, Open }

    /// <summary>Turns the accessible label of a mic button into a state. Pure logic, no Windows calls.</summary>
    /// <remarks>The label names the action, so "Mute" means the mic is open and "Unmute" means it is muted.</remarks>
    public static class MuteLabel
    {
        public const string TeamsButtonId = "microphone-button";
        const RegexOptions O = RegexOptions.CultureInvariant;

        static readonly Regex Others = new Regex(
            @"\b(all|everyone|everybody|participants?|attendees?|notifications?|conversation|chat|channel|tab|site|speakers?|video|thread)\b" +
            @"|الكل|الجميع|مشارك|الاشعارات|المحادثه|المحادثة|الدردشة|القناة|علامة التبويب", O);
        static readonly Regex MicWord = new Regex(@"\b(mic|microphone|my audio)\b|ميكروفون|المايك", O);

        static readonly Regex NowOpen = new Regex(@"currently unmuted|\b(mic|microphone) (is )?(on|unmuted)$", O);
        static readonly Regex NowMuted = new Regex(@"currently muted|\b(mic|microphone) (is )?(off|muted)$", O);
        static readonly Regex ActionMute = new Regex(
            @"^mute\b|^turn off (your |the |my )?(mic|microphone)\b|^كتم|^(ايقاف|اغلاق)( تشغيل)? (الميكروفون|ميكروفون|المايك)", O);
        static readonly Regex ActionUnmute = new Regex(
            @"^unmute\b|^turn on (your |the |my )?(mic|microphone)\b|^الغاء (ال)?كتم|^تشغيل (الميكروفون|ميكروفون|المايك)", O);
        // "Mute", "Mute my audio", "Mute mic"; not "Mute Sara".
        static readonly Regex OwnTarget = new Regex(
            @"^(un)?mute( (my |your |the )?(mic|microphone|audio|self|myself|yourself))?$|^(الغاء )?(ال)?كتم( (الصوت|صوتي|الميكروفون|ميكروفون|المايك))?$", O);

        public static string Normalize(string s)
        {
            if (string.IsNullOrEmpty(s)) return "";
            var b = new StringBuilder(s.Length);
            foreach (var c in s.Normalize(NormalizationForm.FormD).ToLowerInvariant())
            {
                if (c >= '\u0300' && c <= '\u036F') continue;                 // é, ü, ç and the like
                if (c >= '\u064B' && c <= '\u0655') continue;                 // Arabic vowel marks
                if (c == '\u200E' || c == '\u200F' || c == '\u0640' || (c >= '\u202A' && c <= '\u202E') || (c >= '\u2066' && c <= '\u2069')) continue;
                b.Append(c == 'ı' ? 'i' : char.IsWhiteSpace(c) ? ' ' : c);
            }
            // Drop the shortcut hint: "Mute (Ctrl+Shift+M)", "Mute my audio, Alt+A", "Unmute Ctrl+D".
            var t = Regex.Replace(b.ToString().Normalize(NormalizationForm.FormC), @"\s*[\(\[][^\)\]]*[\)\]]\s*$", "", O);
            t = Regex.Replace(t, @"[\s,]*\b(ctrl|alt|shift|⌘|cmd)\s*\+.*$", "", O);
            return Regex.Replace(t, @"\s+", " ", O).Trim(' ', ',', '.');
        }

        /// <param name="bareMute">Accept a label that does not mention the mic. False in browsers, where a video player has "Mute" too.</param>
        /// <param name="pressed">Set when the app keeps one label and toggles the button (Discord): pressed means muted.</param>
        /// <returns>Open or Muted, or Unknown when this is not the user's own mic button.</returns>
        public static MicState Classify(string name, string automationId, bool bareMute, bool? pressed = null)
        {
            var n = Normalize(name);
            if (n.Length == 0 || n.Length > 80) return MicState.Unknown;
            bool sure = automationId == TeamsButtonId;
            if (!sure && Others.IsMatch(n)) return MicState.Unknown;

            if (NowOpen.IsMatch(n)) return MicState.Open;
            if (NowMuted.IsMatch(n)) return MicState.Muted;

            var other = MuteWords.Find(n, !sure && !bareMute);
            if (other != MicState.Unknown) return other == MicState.Open && pressed == true ? MicState.Muted : other;

            if (!sure && !MicWord.IsMatch(n) && !(bareMute && OwnTarget.IsMatch(n))) return MicState.Unknown;
            if (ActionUnmute.IsMatch(n)) return MicState.Muted;
            if (ActionMute.IsMatch(n)) return pressed == true ? MicState.Muted : MicState.Open;
            return MicState.Unknown;
        }

    }
}
