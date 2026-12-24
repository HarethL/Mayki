// Copyright (c) 2026 Harith Alammash
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace Mayki
{
    public struct CaptureUse { public int Pid; public bool DeviceMuted; }

    /// <summary>Asks Windows which processes are capturing from a microphone right now.</summary>
    static class CoreAudio
    {
        public static List<CaptureUse> ActiveCaptures() { return Scan((d, list) => ReadDevice(d, list, false)); }

        static List<CaptureUse> Scan(Action<IMMDevice, List<CaptureUse>> read)
        {
            var result = new List<CaptureUse>();
            IMMDeviceEnumerator en = null; IMMDeviceCollection devs = null;
            try
            {
                en = (IMMDeviceEnumerator)new MMDeviceEnumerator();
                if (en.EnumAudioEndpoints(1 /*eCapture*/, 1 /*ACTIVE*/, out devs) != 0) return result;
                devs.GetCount(out var n);
                for (uint i = 0; i < n; i++)
                {
                    IMMDevice d = null;
                    try { if (devs.Item(i, out d) == 0) read(d, result); }
                    catch (COMException) { }      // unplugged while reading
                    catch (InvalidCastException) { }
                    finally { Free(d); }
                }
            }
            finally { Free(devs); Free(en); }
            return result;
        }

        static void ReadDevice(IMMDevice d, List<CaptureUse> result, bool unmute)
        {
            object mgr = null, vol = null; IAudioSessionEnumerator se = null;
            try
            {
                var iid = typeof(IAudioSessionManager2).GUID;
                if (d.Activate(ref iid, 23, IntPtr.Zero, out mgr) != 0) return;
                if (((IAudioSessionManager2)mgr).GetSessionEnumerator(out se) != 0) return;
                se.GetCount(out var n);
                bool? muted = null;
                for (int i = 0; i < n; i++)
                {
                    IAudioSessionControl2 s = null;
                    try
                    {
                        if (se.GetSession(i, out s) != 0) continue;
                        if (s.GetState(out var state) != 0 || state != 1 /*Active*/) continue;
                        s.GetProcessId(out var pid);
                        if (pid == 0) continue;
                        if (muted == null)
                        {
                            muted = false;
                            var vid = typeof(IAudioEndpointVolume).GUID;
                            if (d.Activate(ref vid, 23, IntPtr.Zero, out vol) == 0 && ((IAudioEndpointVolume)vol).GetMute(out var m) == 0) muted = m != 0;
                            if (unmute && muted == true) ((IAudioEndpointVolume)vol).SetMute(0, IntPtr.Zero);
                        }
                        result.Add(new CaptureUse { Pid = (int)pid, DeviceMuted = muted.Value });
                    }
                    finally { Free(s); }
                }
            }
            finally { Free(vol); Free(se); Free(mgr); }
        }

        /// <summary>Turns off the Windows mute of every microphone in use. Needs no special rights.</summary>
        public static void UnmuteInWindows() { Scan((d, list) => ReadDevice(d, list, true)); }

        /// <summary>Loudness meters of the microphones that some app already has open. Windows measures; no sound is read here.</summary>
        public sealed class Meters : IDisposable
        {
            readonly List<object> list = new List<object>();
            public Meters()
            {
                IMMDeviceEnumerator en = null; IMMDeviceCollection devs = null;
                try
                {
                    en = (IMMDeviceEnumerator)new MMDeviceEnumerator();
                    if (en.EnumAudioEndpoints(1, 1, out devs) != 0) return;
                    devs.GetCount(out var n);
                    for (uint i = 0; i < n; i++)
                    {
                        IMMDevice d = null;
                        try
                        {
                            var iid = typeof(IAudioMeterInformation).GUID;
                            if (devs.Item(i, out d) == 0 && d.Activate(ref iid, 23, IntPtr.Zero, out var m) == 0) list.Add(m);
                        }
                        finally { Free(d); }
                    }
                }
                finally { Free(devs); Free(en); }
            }
            public float Peak()
            {
                float max = 0;
                foreach (IAudioMeterInformation m in list) if (m.GetPeakValue(out var p) == 0 && p > max) max = p;
                return max;
            }
            public void Dispose() { foreach (var m in list) Free(m); list.Clear(); }
        }

        static void Free(object o) { if (o != null && Marshal.IsComObject(o)) Marshal.ReleaseComObject(o); }

        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator { }

        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDeviceEnumerator { [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IMMDeviceCollection devs); }

        [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDeviceCollection { [PreserveSig] int GetCount(out uint n); [PreserveSig] int Item(uint i, out IMMDevice d); }

        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }

        [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioSessionManager2
        {
            [PreserveSig] int GetAudioSessionControl(IntPtr a, int b, out IntPtr c);
            [PreserveSig] int GetSimpleAudioVolume(IntPtr a, int b, out IntPtr c);
            [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator e);
        }

        [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioSessionEnumerator { [PreserveSig] int GetCount(out int n); [PreserveSig] int GetSession(int i, out IAudioSessionControl2 s); }

        [ComImport, Guid("BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioSessionControl2
        {
            [PreserveSig] int GetState(out int state);
            [PreserveSig] int GetDisplayName(out IntPtr s);
            [PreserveSig] int SetDisplayName(IntPtr s, IntPtr g);
            [PreserveSig] int GetIconPath(out IntPtr s);
            [PreserveSig] int SetIconPath(IntPtr s, IntPtr g);
            [PreserveSig] int GetGroupingParam(out Guid g);
            [PreserveSig] int SetGroupingParam(IntPtr g, IntPtr c);
            [PreserveSig] int RegisterAudioSessionNotification(IntPtr n);
            [PreserveSig] int UnregisterAudioSessionNotification(IntPtr n);
            [PreserveSig] int GetSessionIdentifier(out IntPtr s);
            [PreserveSig] int GetSessionInstanceIdentifier(out IntPtr s);
            [PreserveSig] int GetProcessId(out uint pid);
        }

        [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioMeterInformation { [PreserveSig] int GetPeakValue(out float peak); }

        [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioEndpointVolume
        {
            [PreserveSig] int RegisterControlChangeNotify(IntPtr n);
            [PreserveSig] int UnregisterControlChangeNotify(IntPtr n);
            [PreserveSig] int GetChannelCount(out int n);
            [PreserveSig] int SetMasterVolumeLevel(float f, IntPtr g);
            [PreserveSig] int SetMasterVolumeLevelScalar(float f, IntPtr g);
            [PreserveSig] int GetMasterVolumeLevel(out float f);
            [PreserveSig] int GetMasterVolumeLevelScalar(out float f);
            [PreserveSig] int SetChannelVolumeLevel(uint c, float f, IntPtr g);
            [PreserveSig] int SetChannelVolumeLevelScalar(uint c, float f, IntPtr g);
            [PreserveSig] int GetChannelVolumeLevel(uint c, out float f);
            [PreserveSig] int GetChannelVolumeLevelScalar(uint c, out float f);
            [PreserveSig] int SetMute(int m, IntPtr g);
            [PreserveSig] int GetMute(out int m);
        }
    }
}
