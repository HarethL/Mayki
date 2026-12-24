// Copyright (c) 2026 Harith Alammash
using System;

namespace Mayki
{
    /// <summary>Decides from loudness numbers alone whether someone is talking. It never sees the sound itself.</summary>
    public sealed class VoiceDetector
    {
        const float Quiet = 0.02f;          // below about -34 dB counts as silence whatever the room
        const float OverRoom = 4f;          // speech stands this far above the room noise
        const int NeedMs = 500, HoldMs = 3000;

        float room = 0.005f;
        int loud, hold;

        /// <param name="peak">Loudest sample since the last call, 0 to 1.</param>
        public bool Add(float peak, int ms)
        {
            bool isLoud = peak > Math.Max(Quiet, room * OverRoom);
            // Follow the room down fast and up slowly, so a fan is learned but a sentence is not.
            room += (peak - room) * Math.Min(1f, ms / (peak < room ? 300f : 15000f));
            // Speech has gaps between words; a key press or a cough is over before this fills up.
            loud = isLoud ? Math.Min(NeedMs * 2, loud + ms) : Math.Max(0, loud - ms / 2);
            if (loud >= NeedMs) hold = HoldMs; else hold = Math.Max(0, hold - ms);
            return hold > 0;
        }

        public void Reset() { loud = 0; hold = 0; }
    }
}
