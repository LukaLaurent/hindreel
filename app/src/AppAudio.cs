using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32;

namespace Hindreel
{
    [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioSessionManager2
    {
        [PreserveSig] int GetAudioSessionControl(IntPtr guid, int flags, out IntPtr control);
        [PreserveSig] int GetSimpleAudioVolume(IntPtr guid, int flags, out IntPtr volume);
        [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator sessions);
    }

    [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioSessionEnumerator
    {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int GetSession(int index, [MarshalAs(UnmanagedType.IUnknown)] out object session);
    }

    [ComImport, Guid("BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioSessionControl2
    {
        [PreserveSig] int GetState(out int state);
        [PreserveSig] int GetDisplayName(out IntPtr name);
        [PreserveSig] int SetDisplayName(IntPtr name, IntPtr context);
        [PreserveSig] int GetIconPath(out IntPtr path);
        [PreserveSig] int SetIconPath(IntPtr path, IntPtr context);
        [PreserveSig] int GetGroupingParam(out Guid group);
        [PreserveSig] int SetGroupingParam(IntPtr group, IntPtr context);
        [PreserveSig] int RegisterAudioSessionNotification(IntPtr client);
        [PreserveSig] int UnregisterAudioSessionNotification(IntPtr client);
        [PreserveSig] int GetSessionIdentifier(out IntPtr id);
        [PreserveSig] int GetSessionInstanceIdentifier(out IntPtr id);
        [PreserveSig] int GetProcessId(out uint pid);
        [PreserveSig] int IsSystemSoundsSession();
        [PreserveSig] int SetDuckingPreference(bool optOut);
    }

    [ComImport, Guid("72A22D78-CDE4-431D-B8CC-843A71199B6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IActivateAudioInterfaceAsyncOperation
    {
        [PreserveSig] int GetActivateResult(out int result, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
    }

    [ComImport, Guid("41D949AB-9862-444A-80F6-C261334DA5EB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IActivateAudioInterfaceCompletionHandler
    {
        [PreserveSig] int ActivateCompleted(IActivateAudioInterfaceAsyncOperation operation);
    }

    [ComImport, Guid("94EA2B94-E9CC-49E0-C0FF-EE64CA8F5B90"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IAgileObject { }

    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public sealed class AudioActivation : IActivateAudioInterfaceCompletionHandler, IAgileObject
    {
        public readonly ManualResetEvent Done = new ManualResetEvent(false);
        public int Result = unchecked((int)0x80004005);
        public object Client;

        public int ActivateCompleted(IActivateAudioInterfaceAsyncOperation operation)
        {
            try
            {
                int hr;
                object o;
                int r = operation.GetActivateResult(out hr, out o);
                Result = r < 0 ? r : hr;
                Client = o;
            }
            catch (Exception ex) { Result = Marshal.GetHRForException(ex); }
            finally { Done.Set(); }
            return 0;
        }
    }

    internal sealed class AppSession
    {
        public int Pid;
        public string Exe;
        public string Name;
        public bool Playing;
    }

    internal sealed class AppPlan
    {
        public int Exclude;
        public readonly List<int> Include = new List<int>();
        public readonly Dictionary<int, float> Gains = new Dictionary<int, float>();

        public float GainOf(int pid) { float g; return Gains.TryGetValue(pid, out g) ? g : 1f; }

        public string Key
        {
            get
            {
                if (Exclude != 0) return "X" + Exclude;
                List<int> s = new List<int>(Include);
                s.Sort();
                StringBuilder b = new StringBuilder("I");
                foreach (int p in s) b.Append(':').Append(p);
                return b.ToString();
            }
        }
    }

    internal static class AppAudio
    {
        [DllImport("Mmdevapi.dll", ExactSpelling = true)]
        private static extern int ActivateAudioInterfaceAsync([MarshalAs(UnmanagedType.LPWStr)] string path, ref Guid iid, IntPtr parameters, IActivateAudioInterfaceCompletionHandler handler, out IActivateAudioInterfaceAsyncOperation operation);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct PROCESSENTRY32
        {
            public uint dwSize;
            public uint cntUsage;
            public uint th32ProcessID;
            public IntPtr th32DefaultHeapID;
            public uint th32ModuleID;
            public uint cntThreads;
            public uint th32ParentProcessID;
            public int pcPriClassBase;
            public uint dwFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string szExeFile;
        }

        [DllImport("kernel32.dll", SetLastError = true)] private static extern IntPtr CreateToolhelp32Snapshot(uint flags, uint pid);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern bool Process32FirstW(IntPtr snap, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern bool Process32NextW(IntPtr snap, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr h);

        private static int build = -1;

        public static bool Supported
        {
            get
            {
                if (build < 0)
                {
                    build = 0;
                    try
                    {
                        using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion"))
                        {
                            int b;
                            if (k != null && int.TryParse(k.GetValue("CurrentBuildNumber") as string, out b)) build = b;
                        }
                    }
                    catch { }
                }
                return build >= 20348;
            }
        }

        public static string Key(string exe) { return (exe ?? "").Trim().ToLowerInvariant(); }

        public static List<AppSession> Sessions()
        {
            List<AppSession> list = new List<AppSession>();
            Thread t = new Thread(delegate() { try { list = SessionsHere(); } catch (Exception ex) { Log.Warn("App sounds: " + ex.Message); } });
            t.SetApartmentState(ApartmentState.MTA);
            t.IsBackground = true;
            t.Start();
            t.Join(5000);
            return list;
        }

        public static List<AppSession> SessionsHere() { return SessionsHere(true); }

        public static List<AppSession> SessionsHere(bool names)
        {
            Dictionary<int, AppSession> map = new Dictionary<int, AppSession>();
            int self = Process.GetCurrentProcess().Id;
            IMMDeviceEnumerator en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo();
            try
            {
                IMMDeviceCollection col;
                if (en.EnumAudioEndpoints(AudioDevices.Render, 1, out col) != 0) return new List<AppSession>();
                int n;
                col.GetCount(out n);
                for (int i = 0; i < n; i++)
                {
                    IMMDevice d;
                    if (col.Item(i, out d) != 0) continue;
                    try { ReadSessions(d, map, self); }
                    catch { }
                    finally { Marshal.ReleaseComObject(d); }
                }
                Marshal.ReleaseComObject(col);
            }
            finally { Marshal.ReleaseComObject(en); }
            List<AppSession> list = new List<AppSession>();
            foreach (AppSession s in map.Values)
            {
                try
                {
                    using (Process p = Process.GetProcessById(s.Pid))
                    {
                        s.Exe = p.ProcessName + ".exe";
                        string name = null;
                        if (names) try { name = p.MainModule.FileVersionInfo.FileDescription; } catch { }
                        s.Name = string.IsNullOrEmpty(name) || name.Trim().Length == 0 ? p.ProcessName : name.Trim();
                    }
                    list.Add(s);
                }
                catch { }
            }
            return list;
        }

        private static void ReadSessions(IMMDevice d, Dictionary<int, AppSession> map, int self)
        {
            Guid iid = typeof(IAudioSessionManager2).GUID;
            object o;
            if (d.Activate(ref iid, 23, IntPtr.Zero, out o) != 0 || o == null) return;
            IAudioSessionManager2 mgr = (IAudioSessionManager2)o;
            IAudioSessionEnumerator sessions = null;
            try
            {
                if (mgr.GetSessionEnumerator(out sessions) != 0 || sessions == null) return;
                int count;
                sessions.GetCount(out count);
                for (int i = 0; i < count; i++)
                {
                    object so;
                    if (sessions.GetSession(i, out so) != 0 || so == null) continue;
                    try
                    {
                        IAudioSessionControl2 c = so as IAudioSessionControl2;
                        if (c == null || c.IsSystemSoundsSession() == 0) continue;
                        uint pid;
                        if (c.GetProcessId(out pid) < 0 || pid == 0 || pid == self) continue;
                        int state;
                        c.GetState(out state);
                        AppSession s;
                        if (!map.TryGetValue((int)pid, out s)) { s = new AppSession(); s.Pid = (int)pid; map[s.Pid] = s; }
                        if (state == 1) s.Playing = true;
                    }
                    finally { Marshal.ReleaseComObject(so); }
                }
            }
            finally
            {
                if (sessions != null) Marshal.ReleaseComObject(sessions);
                Marshal.ReleaseComObject(mgr);
            }
        }

        private static Dictionary<int, int> Parents()
        {
            Dictionary<int, int> map = new Dictionary<int, int>();
            IntPtr snap = CreateToolhelp32Snapshot(2, 0);
            if (snap == IntPtr.Zero || snap == new IntPtr(-1)) return map;
            try
            {
                PROCESSENTRY32 e = new PROCESSENTRY32();
                e.dwSize = (uint)Marshal.SizeOf(typeof(PROCESSENTRY32));
                if (!Process32FirstW(snap, ref e)) return map;
                do { map[(int)e.th32ProcessID] = (int)e.th32ParentProcessID; }
                while (Process32NextW(snap, ref e));
            }
            finally { CloseHandle(snap); }
            return map;
        }

        private static bool Descends(int pid, int ancestor, Dictionary<int, int> parents)
        {
            HashSet<int> seen = new HashSet<int>();
            int cur = pid;
            for (int i = 0; i < 64; i++)
            {
                int up;
                if (!parents.TryGetValue(cur, out up) || up == 0 || !seen.Add(up)) return false;
                if (up == ancestor) return true;
                cur = up;
            }
            return false;
        }

        public static AppPlan Plan(Dictionary<string, float> gains)
        {
            if (gains == null || gains.Count == 0 || !Supported) return null;
            List<AppSession> sessions = SessionsHere(false);
            Dictionary<int, float> gain = new Dictionary<int, float>();
            List<int> excluded = new List<int>(), others = new List<int>();
            bool custom = false;
            foreach (AppSession s in sessions)
            {
                float g;
                if (!gains.TryGetValue(Key(s.Exe), out g)) g = 1f;
                gain[s.Pid] = g;
                if (g <= 0f) excluded.Add(s.Pid);
                else { others.Add(s.Pid); if (g != 1f) custom = true; }
            }
            if (excluded.Count == 0 && !custom) return null;
            Dictionary<int, int> parents = Parents();
            AppPlan plan = new AppPlan();
            if (!custom && excluded.Count == 1)
            {
                bool safe = true;
                foreach (int o in others) if (Descends(o, excluded[0], parents)) { safe = false; break; }
                if (safe) { plan.Exclude = excluded[0]; return plan; }
            }
            List<int> keep = new List<int>();
            foreach (int o in others)
            {
                bool covers = false;
                foreach (AppSession x in sessions)
                    if (x.Pid != o && gain[x.Pid] != gain[o] && Descends(x.Pid, o, parents)) { covers = true; break; }
                if (!covers) keep.Add(o);
            }
            foreach (int k in keep)
            {
                bool child = false;
                foreach (int a in keep) if (a != k && Descends(k, a, parents)) { child = true; break; }
                if (!child) { plan.Include.Add(k); plan.Gains[k] = gain[k]; }
            }
            return plan;
        }
        public static IAudioClient Open(int pid, bool exclude, out EventWaitHandle ev)
        {
            ev = null;
            IntPtr blob = Marshal.AllocCoTaskMem(12);
            IntPtr pv = Marshal.AllocCoTaskMem(24);
            IntPtr fmt = Marshal.AllocCoTaskMem(18);
            try
            {
                Marshal.WriteInt32(blob, 0, 1);
                Marshal.WriteInt32(blob, 4, pid);
                Marshal.WriteInt32(blob, 8, exclude ? 1 : 0);
                for (int i = 0; i < 24; i += 4) Marshal.WriteInt32(pv, i, 0);
                Marshal.WriteInt16(pv, 0, 65);
                Marshal.WriteInt32(pv, 8, 12);
                Marshal.WriteIntPtr(pv, 16, blob);
                AudioActivation done = new AudioActivation();
                Guid iid = typeof(IAudioClient).GUID;
                IActivateAudioInterfaceAsyncOperation op;
                int hr = ActivateAudioInterfaceAsync("VAD\\Process_Loopback", ref iid, pv, done, out op);
                if (hr < 0) throw new InvalidOperationException("Activate failed (0x" + hr.ToString("X8") + ")");
                if (!done.Done.WaitOne(5000)) throw new InvalidOperationException("Activate timed out");
                if (op != null) Marshal.ReleaseComObject(op);
                if (done.Result < 0 || done.Client == null) throw new InvalidOperationException("Activate failed (0x" + done.Result.ToString("X8") + ")");
                IAudioClient client = (IAudioClient)done.Client;
                Marshal.WriteInt16(fmt, 0, 3);
                Marshal.WriteInt16(fmt, 2, 2);
                Marshal.WriteInt32(fmt, 4, AudioSource.Rate);
                Marshal.WriteInt32(fmt, 8, AudioSource.Rate * 8);
                Marshal.WriteInt16(fmt, 12, 8);
                Marshal.WriteInt16(fmt, 14, 32);
                Marshal.WriteInt16(fmt, 16, 0);
                int flags = 0x00020000 | 0x00040000 | 0x08000000 | unchecked((int)0x80000000);
                hr = client.Initialize(0, flags, 2000000, 0, fmt, IntPtr.Zero);
                if (hr < 0) { Marshal.ReleaseComObject(client); throw new InvalidOperationException("Initialize failed (0x" + hr.ToString("X8") + ")"); }
                ev = new EventWaitHandle(false, EventResetMode.AutoReset);
                hr = client.SetEventHandle(ev.SafeWaitHandle.DangerousGetHandle());
                if (hr < 0) { ev.Dispose(); ev = null; Marshal.ReleaseComObject(client); throw new InvalidOperationException("SetEventHandle failed (0x" + hr.ToString("X8") + ")"); }
                return client;
            }
            finally
            {
                Marshal.FreeCoTaskMem(blob);
                Marshal.FreeCoTaskMem(pv);
                Marshal.FreeCoTaskMem(fmt);
            }
        }
    }
}
