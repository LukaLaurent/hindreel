$ErrorActionPreference = 'Stop'
$scriptPath = $MyInvocation.MyCommand.Path
$splash = $null
$argList = @($args)
$quiet = @('--selftest', '--render-ui', '--exit', '--write-assets', '--uninstall', '--autostart') | Where-Object { $argList -contains $_ }

function Show-Splash {
    $existing = $null
    if ([System.Threading.Mutex]::TryOpenExisting('Local\Hindreel-5d2a9c17', [ref]$existing)) { $existing.Dispose(); return $null }
    $ab = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName 'HindreelSplash'), 'Run')
    $tb = $ab.DefineDynamicModule('HindreelSplash').DefineType('HindreelSplash.Native', 'Public,Class')
    [void]$tb.DefinePInvokeMethod('SetProcessDpiAwarenessContext', 'user32.dll', 'Public,Static,PinvokeImpl', 'Standard', [bool], [Type[]]@([IntPtr]), 'Winapi', 'Auto')
    [void]$tb.DefinePInvokeMethod('DwmSetWindowAttribute', 'dwmapi.dll', 'Public,Static,PinvokeImpl', 'Standard', [int], [Type[]]@([IntPtr], [int], [int].MakeByRefType(), [int]), 'Winapi', 'Auto')
    $native = $tb.CreateType()
    try { [void]$native::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch { }
    $root = Split-Path -Parent (Split-Path -Parent $scriptPath)
    $assets = Join-Path $root 'assets'
    $g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
    $sc = $g.DpiX / 96.0
    $g.Dispose()
    $fonts = New-Object System.Drawing.Text.PrivateFontCollection
    foreach ($f in 'Poppins-SemiBold.ttf', 'Inter-Regular.ttf') {
        $p = Join-Path $assets ('fonts\' + $f)
        if (Test-Path $p) { $fonts.AddFontFile($p) }
    }
    $head = 'Segoe UI Semibold'; $body = 'Segoe UI'
    foreach ($fam in $fonts.Families) {
        if ($fam.Name -like '*Poppins*') { $head = $fam }
        if ($fam.Name -like '*Inter*') { $body = $fam }
    }
    $charcoal = [System.Drawing.Color]::FromArgb(32, 37, 43)
    $form = New-Object System.Windows.Forms.Form
    $form.FormBorderStyle = 'None'
    $form.StartPosition = 'CenterScreen'
    $form.ShowInTaskbar = $true
    $form.Text = 'Hindreel'
    $form.BackColor = $charcoal
    $form.ClientSize = New-Object System.Drawing.Size ([int](360 * $sc)), ([int](250 * $sc))
    $ico = Join-Path $assets 'icon.ico'
    if (Test-Path $ico) { $form.Icon = New-Object System.Drawing.Icon $ico }
    $logoPath = Join-Path $assets 'logo.png'
    if (Test-Path $logoPath) {
        $logo = New-Object System.Windows.Forms.PictureBox
        $logo.SizeMode = 'Zoom'
        $logo.Image = [System.Drawing.Image]::FromFile($logoPath)
        $logo.Size = New-Object System.Drawing.Size ([int](72 * $sc)), ([int](72 * $sc))
        $logo.Location = New-Object System.Drawing.Point ([int](($form.ClientSize.Width - $logo.Width) / 2)), ([int](40 * $sc))
        $form.Controls.Add($logo)
    }
    $title = New-Object System.Windows.Forms.Label
    $title.UseCompatibleTextRendering = $true
    $title.Text = 'Hindreel'
    $title.ForeColor = [System.Drawing.Color]::FromArgb(245, 243, 239)
    $title.Font = New-Object System.Drawing.Font($head, [single](20 * $sc), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $title.TextAlign = 'MiddleCenter'
    $title.SetBounds(0, [int](122 * $sc), $form.ClientSize.Width, [int](34 * $sc))
    $form.Controls.Add($title)
    $sub = New-Object System.Windows.Forms.Label
    $sub.UseCompatibleTextRendering = $true
    $sub.Text = if ([Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'fr') { 'Chargement...' } else { 'Loading...' }
    $sub.ForeColor = [System.Drawing.Color]::FromArgb(163, 170, 177)
    $sub.Font = New-Object System.Drawing.Font($body, [single](13 * $sc), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $sub.TextAlign = 'MiddleCenter'
    $sub.SetBounds(0, [int](158 * $sc), $form.ClientSize.Width, [int](22 * $sc))
    $form.Controls.Add($sub)
    $novaPath = Join-Path $assets 'nova.png'
    $powered = New-Object System.Windows.Forms.Label
    $powered.UseCompatibleTextRendering = $true
    $powered.Text = 'Powered by Nova'
    $powered.ForeColor = [System.Drawing.Color]::FromArgb(111, 118, 126)
    $powered.Font = New-Object System.Drawing.Font($body, [single](11.5 * $sc), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $powered.AutoSize = $true
    $form.Controls.Add($powered)
    $pw = $powered.PreferredWidth
    $nw = [int](18 * $sc)
    $x = [int](($form.ClientSize.Width - $pw - $nw - 6 * $sc) / 2)
    $y = [int](212 * $sc)
    if (Test-Path $novaPath) {
        $nova = New-Object System.Windows.Forms.PictureBox
        $nova.SizeMode = 'Zoom'
        $nova.Image = [System.Drawing.Image]::FromFile($novaPath)
        $nova.SetBounds($x, $y, $nw, $nw)
        $form.Controls.Add($nova)
        $x += $nw + [int](6 * $sc)
    }
    $powered.Location = New-Object System.Drawing.Point $x, ([int]($y + ($nw - $powered.PreferredHeight) / 2))
    $form.Show()
    try {
        $round = 2
        [void]$native::DwmSetWindowAttribute($form.Handle, 33, [ref]$round, 4)
        $dark = 1
        [void]$native::DwmSetWindowAttribute($form.Handle, 20, [ref]$dark, 4)
    } catch { }
    $form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
    return $form
}

$sources = @(
@'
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
'@,
@'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class AppSoundItem
    {
        public string Exe;
        public string Name;
        public bool Playing;
        public int Volume = 100;
        public bool Muted;
    }

    internal static class AppSounds
    {
        public static string Hint(Settings c)
        {
            if (!AppAudio.Supported) return L.T("appSoundsNeeds");
            List<string> parts = new List<string>();
            foreach (AppVolume v in c.AppVolumes)
            {
                if (v.Muted) parts.Add(L.F("appIsMuted", v.Name));
                else if (v.Volume != 100) parts.Add(v.Name + " " + v.Volume + " %");
            }
            return parts.Count == 0 ? L.T("appSoundsAll") : string.Join(", ", parts.ToArray());
        }

        private static List<AppSoundItem> Items(Settings c)
        {
            Dictionary<string, AppSoundItem> map = new Dictionary<string, AppSoundItem>();
            foreach (AppSession s in AppAudio.Sessions())
            {
                string k = AppAudio.Key(s.Exe);
                AppSoundItem it;
                if (!map.TryGetValue(k, out it))
                {
                    it = new AppSoundItem();
                    it.Exe = s.Exe;
                    it.Name = s.Name;
                    map[k] = it;
                }
                if (s.Playing) it.Playing = true;
            }
            foreach (AppVolume v in c.AppVolumes)
            {
                string k = AppAudio.Key(v.Exe);
                AppSoundItem it;
                if (!map.TryGetValue(k, out it))
                {
                    it = new AppSoundItem();
                    it.Exe = v.Exe;
                    it.Name = v.Name;
                    map[k] = it;
                }
                it.Volume = v.Volume;
                it.Muted = v.Muted;
            }
            List<AppSoundItem> list = new List<AppSoundItem>(map.Values);
            list.Sort(delegate(AppSoundItem a, AppSoundItem b) { return string.Compare(a.Name, b.Name, StringComparison.CurrentCultureIgnoreCase); });
            return list;
        }

        public static void Show(IWin32Window owner, float sc, TrayApp app)
        {
            using (Form f = Build(sc, app, Items(app.Cfg))) f.ShowDialog(owner);
        }

        public static Form Build(float sc, TrayApp app, List<AppSoundItem> items)
        {
            Func<float, int> D = delegate(float v) { return (int)Math.Round(v * sc); };
            Palette p = Theme.P;
            Form f = new DialogShell();
            f.Text = "Hindreel";
            f.BackColor = p.Bg;
            f.Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            int w = D(560), pad = D(26);
            Label t = Ui.Text(L.T("appSounds"), Fonts.Head(19f * sc), p.Text, p.Bg);
            t.Location = new Point(pad, D(24));
            t.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(t);
            Label b = Ui.Text(L.T("appSoundsText"), Fonts.Body(14f * sc), p.Muted, p.Bg);
            b.Location = new Point(pad, t.Top + t.PreferredHeight + D(10));
            b.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(b);
            int y = b.Top + b.PreferredHeight + D(18);
            Action<bool> apply = delegate(bool save)
            {
                if (app == null) return;
                List<AppVolume> list = new List<AppVolume>();
                foreach (AppSoundItem it in items)
                    if (it.Muted || it.Volume != 100)
                    {
                        AppVolume v = new AppVolume();
                        v.Exe = it.Exe;
                        v.Name = it.Name;
                        v.Volume = it.Volume;
                        v.Muted = it.Muted;
                        list.Add(v);
                    }
                app.Cfg.AppVolumes = list;
                app.Rec.SetAppGains(app.Cfg.AppGains);
                if (!save) return;
                app.Cfg.Save();
                Log.Info("App sounds: " + (list.Count == 0 ? "all normal" : AppSounds.Hint(app.Cfg)));
            };
            if (items.Count == 0)
            {
                Card empty = new Card(sc);
                Label e = Ui.Text(L.T("appSoundsEmpty"), Fonts.Body(13.5f * sc), p.Muted, p.Surface);
                e.MaximumSize = new Size(w - 2 * pad - D(40), 0);
                e.Location = new Point(D(20), D(18));
                empty.Bounds = new Rectangle(pad, y, w - 2 * pad, e.PreferredHeight + D(36));
                empty.Controls.Add(e);
                f.Controls.Add(empty);
                y = empty.Bottom;
            }
            else
            {
                int rowH = D(66), visible = Math.Min(items.Count, 6);
                bool scroll = items.Count > visible;
                Card card = new Card(sc);
                card.Bounds = new Rectangle(pad, y, w - 2 * pad, visible * rowH + D(10));
                f.Controls.Add(card);
                Pane host = new Pane();
                host.BackColor = p.Surface;
                host.Bounds = new Rectangle(D(5), D(5), card.Width - D(10), card.Height - D(10));
                host.AutoScroll = scroll;
                card.Controls.Add(host);
                int inner = scroll ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
                for (int i = 0; i < items.Count; i++)
                {
                    AppSoundItem it = items[i];
                    AppSoundRow row = new AppSoundRow(sc, it, i > 0);
                    row.Bounds = new Rectangle(0, i * rowH, inner, rowH);
                    IconButton mute = new IconButton(sc, it.Muted ? Glyphs.Muted : Glyphs.Speaker, L.T(it.Muted ? "unmute" : "mute"), false, null);
                    mute.Active = it.Muted;
                    mute.Location = new Point(inner - D(12) - mute.Width, (rowH - mute.Height) / 2);
                    Slider vol = new Slider(sc, 0, 200, 5, it.Volume, D(210));
                    vol.Location = new Point(mute.Left - D(4) - vol.Width, (rowH - vol.Height) / 2);
                    row.TextRight = vol.Left - D(10);
                    mute.Click += delegate
                    {
                        it.Muted = !it.Muted;
                        mute.Glyph = it.Muted ? Glyphs.Muted : Glyphs.Speaker;
                        mute.Active = it.Muted;
                        mute.AccessibleName = L.T(it.Muted ? "unmute" : "mute");
                        row.Invalidate();
                        apply(true);
                    };
                    vol.Changed += delegate
                    {
                        it.Volume = vol.Value;
                        if (it.Muted)
                        {
                            it.Muted = false;
                            mute.Glyph = Glyphs.Speaker;
                            mute.Active = false;
                            row.Invalidate();
                        }
                        apply(false);
                    };
                    vol.Committed += delegate { apply(true); };
                    row.Controls.Add(vol);
                    row.Controls.Add(mute);
                    host.Controls.Add(row);
                }
                y = card.Bottom;
            }
            PillButton ok = new PillButton(sc, L.T("done"), true, delegate { f.DialogResult = DialogResult.OK; f.Close(); });
            ok.Location = new Point(w - pad - ok.Width, y + D(20));
            f.Controls.Add(ok);
            f.ClientSize = new Size(w, ok.Bottom + D(24));
            f.StartPosition = FormStartPosition.CenterParent;
            f.ActiveControl = ok;
            return f;
        }

        public static List<AppSoundItem> Sample()
        {
            List<AppSoundItem> list = new List<AppSoundItem>();
            string[] names = { "Discord", "Google Chrome", "Spotify", "Valorant" };
            int[] vols = { 60, 100, 100, 100 };
            for (int i = 0; i < names.Length; i++)
            {
                AppSoundItem it = new AppSoundItem();
                it.Name = names[i];
                it.Exe = names[i] + ".exe";
                it.Playing = i != 1;
                it.Volume = vols[i];
                it.Muted = names[i] == "Spotify";
                list.Add(it);
            }
            return list;
        }
    }

    internal sealed class AppSoundRow : HoverRow
    {
        private readonly AppSoundItem item;
        private readonly bool divider;
        public int TextRight;

        public AppSoundRow(float sc, AppSoundItem item, bool divider) : base(sc)
        {
            this.item = item;
            this.divider = divider;
            Cursor = Cursors.Default;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            PaintBase(g);
            if (divider && !Hot)
                using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(Sc))))
                    g.DrawLine(pen, D(14), 0, Width - D(14), 0);
            int tx = D(16);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width - D(12)) - tx);
            string sub = item.Muted ? L.T("mutedLabel") : item.Playing ? L.T("playingNow") : null;
            TextFormatFlags fl = TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter;
            if (sub == null)
            {
                TextRenderer.DrawText(g, item.Name, Fonts.Strong(14.5f * Sc), new Rectangle(tx, 0, tw, Height), p.Text, fl);
                return;
            }
            TextRenderer.DrawText(g, item.Name, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(13), tw, D(22)), p.Text, fl);
            TextRenderer.DrawText(g, sub, Fonts.Body(13f * Sc), new Rectangle(tx, D(36), tw, D(20)), p.Muted, fl);
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

namespace Hindreel
{
    internal sealed class WinInfo
    {
        public IntPtr Hwnd;
        public string Exe;
        public string Name;
        public string Title;
        public int Width, Height;
        public RECT Rect;
        public bool Minimized;
    }

    internal static class AppWindows
    {
        private delegate bool EnumProc(IntPtr hwnd, IntPtr lParam);

        [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc proc, IntPtr lParam);
        [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
        [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr hwnd);
        [DllImport("user32.dll")] private static extern bool IsWindow(IntPtr hwnd);
        [DllImport("user32.dll")] private static extern IntPtr GetWindow(IntPtr hwnd, int cmd);
        [DllImport("user32.dll")] private static extern int GetWindowLong(IntPtr hwnd, int index);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowTextLength(IntPtr hwnd);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int max);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr hwnd, StringBuilder text, int max);
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
        [DllImport("dwmapi.dll")] private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out int value, int size);
        [DllImport("dwmapi.dll")] private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT value, int size);

        private static readonly HashSet<string> skipClasses = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd" };

        public static List<WinInfo> All()
        {
            List<WinInfo> list = new List<WinInfo>();
            int self = Process.GetCurrentProcess().Id;
            Dictionary<uint, string[]> names = new Dictionary<uint, string[]>();
            EnumWindows(delegate(IntPtr h, IntPtr l)
            {
                try
                {
                    if (!IsWindowVisible(h) || GetWindow(h, 4) != IntPtr.Zero) return true;
                    if ((GetWindowLong(h, -20) & 0x80) != 0) return true;
                    int cloaked;
                    if (DwmGetWindowAttribute(h, 14, out cloaked, 4) == 0 && cloaked != 0) return true;
                    int len = GetWindowTextLength(h);
                    if (len == 0) return true;
                    StringBuilder cls = new StringBuilder(256);
                    GetClassName(h, cls, 256);
                    if (skipClasses.Contains(cls.ToString())) return true;
                    uint pid;
                    GetWindowThreadProcessId(h, out pid);
                    if (pid == 0 || pid == self) return true;
                    StringBuilder title = new StringBuilder(len + 1);
                    GetWindowText(h, title, len + 1);
                    RECT r;
                    if (DwmGetWindowAttribute(h, 9, out r, Marshal.SizeOf(typeof(RECT))) != 0) return true;
                    bool min = IsIconic(h);
                    if (!min && (r.Width < 160 || r.Height < 100)) return true;
                    string[] n;
                    if (!names.TryGetValue(pid, out n))
                    {
                        n = null;
                        try
                        {
                            using (Process p = Process.GetProcessById((int)pid))
                            {
                                string desc = null;
                                try { desc = p.MainModule.FileVersionInfo.FileDescription; } catch { }
                                n = new[] { p.ProcessName + ".exe", string.IsNullOrEmpty(desc) || desc.Trim().Length == 0 ? p.ProcessName : desc.Trim() };
                            }
                        }
                        catch { }
                        names[pid] = n;
                    }
                    if (n == null) return true;
                    WinInfo w = new WinInfo();
                    w.Hwnd = h;
                    w.Exe = n[0];
                    w.Name = n[1];
                    w.Title = title.ToString();
                    w.Rect = r;
                    w.Width = r.Width;
                    w.Height = r.Height;
                    w.Minimized = min;
                    list.Add(w);
                }
                catch { }
                return true;
            }, IntPtr.Zero);
            return list;
        }

        public static List<WinInfo> List()
        {
            Dictionary<string, WinInfo> best = new Dictionary<string, WinInfo>();
            List<string> order = new List<string>();
            foreach (WinInfo w in All())
            {
                string k = AppAudio.Key(w.Exe);
                WinInfo cur;
                if (!best.TryGetValue(k, out cur)) { best[k] = w; order.Add(k); continue; }
                if (Better(w, cur)) best[k] = w;
            }
            List<WinInfo> list = new List<WinInfo>();
            foreach (string k in order) list.Add(best[k]);
            list.Sort(delegate(WinInfo a, WinInfo b) { return string.Compare(a.Name, b.Name, StringComparison.CurrentCultureIgnoreCase); });
            return list;
        }

        private static bool Better(WinInfo a, WinInfo b)
        {
            if (a.Minimized != b.Minimized) return !a.Minimized;
            return (long)a.Width * a.Height > (long)b.Width * b.Height;
        }

        public static WinInfo Find(string exe)
        {
            if (string.IsNullOrEmpty(exe)) return null;
            string k = AppAudio.Key(exe);
            WinInfo found = null;
            foreach (WinInfo w in All())
                if (AppAudio.Key(w.Exe) == k && (found == null || Better(w, found))) found = w;
            return found;
        }

        [DllImport("user32.dll")] private static extern bool RedrawWindow(IntPtr hwnd, IntPtr rect, IntPtr region, uint flags);

        public static void Nudge(IntPtr hwnd)
        {
            try { RedrawWindow(hwnd, IntPtr.Zero, IntPtr.Zero, 0x485); } catch { }
        }

        public static string Spot(WinInfo w)
        {
            if (w == null || w.Minimized) return "";
            return w.Hwnd.ToInt64() + ":" + w.Rect.Left + "," + w.Rect.Top + "," + w.Rect.Right + "," + w.Rect.Bottom;
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Threading;

namespace Hindreel
{
    [StructLayout(LayoutKind.Sequential)]
    internal struct PROPERTYKEY
    {
        public Guid Fmt;
        public int Pid;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct PROPVARIANT
    {
        public ushort Vt;
        public ushort R1, R2, R3;
        public IntPtr P;
        public IntPtr P2;
    }

    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    internal class MMDeviceEnumeratorCo { }

    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IMMDeviceEnumerator
    {
        [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IMMDeviceCollection devices);
        [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice device);
        [PreserveSig] int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice device);
    }

    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IMMDeviceCollection
    {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int Item(int index, out IMMDevice device);
    }

    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IMMDevice
    {
        [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
        [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore props);
        [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
        [PreserveSig] int GetState(out int state);
    }

    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IPropertyStore
    {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int GetAt(int index, out PROPERTYKEY key);
        [PreserveSig] int GetValue(ref PROPERTYKEY key, out PROPVARIANT value);
    }

    [ComImport, Guid("1CB9AD4C-DBFA-4C32-B178-C2F568A703B2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioClient
    {
        [PreserveSig] int Initialize(int shareMode, int flags, long bufferDuration, long periodicity, IntPtr format, IntPtr session);
        [PreserveSig] int GetBufferSize(out uint frames);
        [PreserveSig] int GetStreamLatency(out long latency);
        [PreserveSig] int GetCurrentPadding(out uint frames);
        [PreserveSig] int IsFormatSupported(int shareMode, IntPtr format, out IntPtr closest);
        [PreserveSig] int GetMixFormat(out IntPtr format);
        [PreserveSig] int GetDevicePeriod(out long def, out long min);
        [PreserveSig] int Start();
        [PreserveSig] int Stop();
        [PreserveSig] int Reset();
        [PreserveSig] int SetEventHandle(IntPtr handle);
        [PreserveSig] int GetService(ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object service);
    }

    [ComImport, Guid("C8ADBD64-E71E-48A0-A4DE-185C395CD317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioCaptureClient
    {
        [PreserveSig] int GetBuffer(out IntPtr data, out uint frames, out uint flags, out ulong position, out ulong qpc);
        [PreserveSig] int ReleaseBuffer(uint frames);
        [PreserveSig] int GetNextPacketSize(out uint frames);
    }

    internal sealed class AudioDevice
    {
        public string Id;
        public string Name;
    }

    internal static class AudioDevices
    {
        public const int Render = 0, Capture = 1;

        [DllImport("ole32.dll")] private static extern int PropVariantClear(ref PROPVARIANT v);

        public static List<AudioDevice> List(int flow)
        {
            List<AudioDevice> list = new List<AudioDevice>();
            Exception error = null;
            Thread t = new Thread(delegate()
            {
                try
                {
                    IMMDeviceEnumerator en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo();
                    IMMDeviceCollection col;
                    if (en.EnumAudioEndpoints(flow, 1, out col) != 0) return;
                    int n;
                    col.GetCount(out n);
                    for (int i = 0; i < n; i++)
                    {
                        IMMDevice d;
                        if (col.Item(i, out d) != 0) continue;
                        AudioDevice a = new AudioDevice();
                        d.GetId(out a.Id);
                        a.Name = FriendlyName(d) ?? a.Id;
                        list.Add(a);
                        Marshal.ReleaseComObject(d);
                    }
                    Marshal.ReleaseComObject(col);
                    Marshal.ReleaseComObject(en);
                }
                catch (Exception ex) { error = ex; }
            });
            t.SetApartmentState(ApartmentState.MTA);
            t.IsBackground = true;
            t.Start();
            t.Join(5000);
            if (error != null) Log.Warn("Audio devices: " + error.Message);
            list.Sort(delegate(AudioDevice a, AudioDevice b) { return string.Compare(a.Name, b.Name, StringComparison.CurrentCultureIgnoreCase); });
            return list;
        }

        public static string FriendlyName(IMMDevice d)
        {
            IPropertyStore ps;
            if (d.OpenPropertyStore(0, out ps) != 0) return null;
            try
            {
                PROPERTYKEY key = new PROPERTYKEY();
                key.Fmt = new Guid("A45C254E-DF1C-4EFD-8020-67D146A850E0");
                key.Pid = 14;
                PROPVARIANT v;
                if (ps.GetValue(ref key, out v) != 0) return null;
                string s = v.Vt == 31 ? Marshal.PtrToStringUni(v.P) : null;
                PropVariantClear(ref v);
                return s;
            }
            finally { Marshal.ReleaseComObject(ps); }
        }
    }

    internal sealed class AudioSource : IDisposable
    {
        public const int Rate = 48000;
        private const int Tick = 10;
        private readonly int flow;
        private readonly string deviceId;
        private volatile float gain;

        public float Gain { get { return gain; } set { gain = Math.Max(0f, Math.Min(4f, value)); } }
        private readonly string label;
        private readonly NamedPipeServerStream pipe;
        private readonly Thread thread;
        private volatile bool stop;

        public readonly string PipePath;
        public volatile float Level;
        private volatile Dictionary<string, float> appGains;
        private volatile bool replan;

        public void SetGains(Dictionary<string, float> gains) { appGains = gains; replan = true; }

        public AudioSource(string label, int flow, string deviceId, float gain)
        {
            this.label = label;
            this.flow = flow;
            this.deviceId = string.IsNullOrEmpty(deviceId) ? null : deviceId;
            this.gain = gain;
            string name = "hindreel-" + label + "-" + Process.GetCurrentProcess().Id + "-" + Environment.TickCount.ToString("x");
            PipePath = @"\\.\pipe\" + name;
            pipe = new NamedPipeServerStream(name, PipeDirection.Out, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous, 0, 1 << 20);
            thread = new Thread(Run);
            thread.IsBackground = true;
            thread.Name = "Audio " + label;
            thread.SetApartmentState(ApartmentState.MTA);
            thread.Priority = ThreadPriority.AboveNormal;
        }

        public void Start() { try { if (!stop && (thread.ThreadState & System.Threading.ThreadState.Unstarted) != 0) thread.Start(); } catch { } }

        private sealed class Capture : IDisposable
        {
            public IAudioClient Client;
            public IAudioCaptureClient Reader;
            public IMMDevice Device;
            public string Id;
            public int Channels, Bits, SourceRate;
            public bool Float;
            public double Phase;
            public float LastL, LastR;
            public readonly List<float> Buf = new List<float>();
            public EventWaitHandle Ev;
            public int Pid;
            public bool Exclude;
            public long LastData = -100000;
            public float AppGain = 1f;

            public void Dispose()
            {
                try { if (Client != null) Client.Stop(); } catch { }
                if (Reader != null) Marshal.ReleaseComObject(Reader);
                if (Client != null) Marshal.ReleaseComObject(Client);
                if (Device != null) Marshal.ReleaseComObject(Device);
                if (Ev != null) Ev.Dispose();
                Reader = null; Client = null; Device = null; Ev = null;
            }
        }

        private Capture Open(IMMDeviceEnumerator en)
        {
            IMMDevice dev = null;
            int hr = deviceId != null ? en.GetDevice(deviceId, out dev) : en.GetDefaultAudioEndpoint(flow, flow == AudioDevices.Render ? 0 : 1, out dev);
            if (hr != 0 || dev == null)
            {
                if (deviceId != null) hr = en.GetDefaultAudioEndpoint(flow, flow == AudioDevices.Render ? 0 : 1, out dev);
                if (hr != 0 || dev == null) return null;
            }
            int state;
            if (dev.GetState(out state) == 0 && state != 1)
            {
                Marshal.ReleaseComObject(dev);
                if (en.GetDefaultAudioEndpoint(flow, flow == AudioDevices.Render ? 0 : 1, out dev) != 0 || dev == null) return null;
            }
            Capture c = new Capture();
            c.Device = dev;
            try
            {
                dev.GetId(out c.Id);
                Guid iid = typeof(IAudioClient).GUID;
                object o;
                Check(dev.Activate(ref iid, 23, IntPtr.Zero, out o), "Activate");
                c.Client = (IAudioClient)o;
                IntPtr fmt;
                Check(c.Client.GetMixFormat(out fmt), "GetMixFormat");
                try
                {
                    ushort tag = (ushort)Marshal.ReadInt16(fmt, 0);
                    c.Channels = Marshal.ReadInt16(fmt, 2);
                    c.SourceRate = Marshal.ReadInt32(fmt, 4);
                    c.Bits = Marshal.ReadInt16(fmt, 14);
                    c.Float = tag == 3;
                    if (tag == 0xFFFE)
                    {
                        byte[] sub = new byte[16];
                        Marshal.Copy(new IntPtr(fmt.ToInt64() + 24), sub, 0, 16);
                        c.Float = new Guid(sub) == new Guid("00000003-0000-0010-8000-00AA00389B71");
                    }
                    int flags = flow == AudioDevices.Render ? 0x00020000 : 0;
                    Check(c.Client.Initialize(0, flags, 10000000, 0, fmt, IntPtr.Zero), "Initialize");
                }
                finally { Marshal.FreeCoTaskMem(fmt); }
                Guid rid = typeof(IAudioCaptureClient).GUID;
                object r;
                Check(c.Client.GetService(ref rid, out r), "GetService");
                c.Reader = (IAudioCaptureClient)r;
                Check(c.Client.Start(), "Start");
                Log.Info("Audio " + label + ": " + AudioDevices.FriendlyName(dev) + " (" + c.SourceRate + " Hz, " + c.Channels + " ch, " + c.Bits + (c.Float ? " bit float)" : " bit)"));
                return c;
            }
            catch
            {
                c.Dispose();
                throw;
            }
        }

        private static void Check(int hr, string what)
        {
            if (hr < 0) throw new InvalidOperationException(what + " failed (0x" + hr.ToString("X8") + ")");
        }

        private string DefaultId(IMMDeviceEnumerator en)
        {
            IMMDevice d;
            if (en.GetDefaultAudioEndpoint(flow, flow == AudioDevices.Render ? 0 : 1, out d) != 0 || d == null) return null;
            string id;
            d.GetId(out id);
            Marshal.ReleaseComObject(d);
            return id;
        }

        private Capture OpenApp(int pid, bool exclude)
        {
            Capture c = new Capture();
            try
            {
                c.Client = AppAudio.Open(pid, exclude, out c.Ev);
                c.Channels = 2;
                c.Bits = 32;
                c.Float = true;
                c.SourceRate = Rate;
                c.Pid = pid;
                c.Exclude = exclude;
                Guid rid = typeof(IAudioCaptureClient).GUID;
                object r;
                Check(c.Client.GetService(ref rid, out r), "GetService");
                c.Reader = (IAudioCaptureClient)r;
                Check(c.Client.Start(), "Start");
                return c;
            }
            catch
            {
                c.Dispose();
                throw;
            }
        }

        private void Reconcile(List<Capture> apps, AppPlan plan)
        {
            for (int i = apps.Count - 1; i >= 0; i--)
            {
                Capture c = apps[i];
                bool keep = plan.Exclude != 0 ? c.Exclude && c.Pid == plan.Exclude : !c.Exclude && plan.Include.Contains(c.Pid);
                if (!keep) { c.Dispose(); apps.RemoveAt(i); }
            }
            List<int> want = new List<int>();
            if (plan.Exclude != 0) want.Add(plan.Exclude); else want.AddRange(plan.Include);
            foreach (int pid in want)
            {
                bool have = false;
                foreach (Capture c in apps) if (c.Pid == pid) { have = true; break; }
                if (have) continue;
                try { apps.Add(OpenApp(pid, plan.Exclude != 0)); }
                catch (Exception ex) { Log.Warn("Audio " + label + ": app " + pid + ": " + ex.Message); }
            }
        }

        private static string Describe(AppPlan plan)
        {
            if (plan == null) return "all apps";
            if (plan.Exclude != 0) return "all apps except process " + plan.Exclude;
            return plan.Include.Count == 0 ? "no app" : "only processes " + string.Join(", ", plan.Include.ConvertAll(delegate(int p) { return p.ToString(); }).ToArray());
        }

        private void Run()
        {
            IMMDeviceEnumerator en = null;
            Capture cap = null;
            List<Capture> apps = new List<Capture>();
            try
            {
                IAsyncResult ar = pipe.BeginWaitForConnection(null, null);
                while (!ar.AsyncWaitHandle.WaitOne(200)) if (stop) return;
                pipe.EndWaitForConnection(ar);
                en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo();
                byte[] outBuf = new byte[Rate * 8];
                float[] mix = new float[Rate * 2];
                Stopwatch clock = Stopwatch.StartNew();
                long written = 0;
                long nextRetry = 0, nextDefaultCheck = 2000, nextPlan = 0;
                int failures = 0;
                string planKey = "S";
                while (!stop)
                {
                    long now = clock.ElapsedMilliseconds;
                    if (replan) { replan = false; nextPlan = 0; }
                    if (flow == AudioDevices.Render && now >= nextPlan)
                    {
                        nextPlan = now + 2000;
                        AppPlan plan = null;
                        try { plan = AppAudio.Plan(appGains); }
                        catch (Exception ex) { Log.Warn("Audio " + label + ": " + ex.Message); }
                        string key = plan == null ? "S" : plan.Key;
                        if (key != planKey)
                        {
                            planKey = key;
                            if (plan == null)
                            {
                                foreach (Capture c in apps) c.Dispose();
                                apps.Clear();
                                nextRetry = 0;
                            }
                            else
                            {
                                if (cap != null) { cap.Dispose(); cap = null; }
                                Reconcile(apps, plan);
                                int wanted = plan.Exclude != 0 ? 1 : plan.Include.Count;
                                if (apps.Count == 0 && wanted > 0)
                                {
                                    Log.Warn("Audio " + label + ": app capture failed, recording all apps");
                                    planKey = "S";
                                    nextPlan = now + 30000;
                                    nextRetry = 0;
                                }
                            }
                            Log.Info("Audio " + label + ": " + (planKey == "S" ? "all apps" : Describe(plan)));
                        }
                        if (plan != null) foreach (Capture c in apps) c.AppGain = c.Exclude ? 1f : plan.GainOf(c.Pid);
                    }
                    if (planKey == "S")
                    {
                        if (cap == null && now >= nextRetry)
                        {
                            try { cap = Open(en); failures = 0; }
                            catch (Exception ex)
                            {
                                if (failures++ < 3) Log.Warn("Audio " + label + ": " + ex.Message);
                                cap = null;
                            }
                            nextRetry = now + 2000;
                        }
                        if (cap != null && deviceId == null && now >= nextDefaultCheck)
                        {
                            nextDefaultCheck = now + 2000;
                            string def = DefaultId(en);
                            if (def != null && def != cap.Id)
                            {
                                Log.Info("Audio " + label + ": default device changed");
                                cap.Dispose();
                                cap = null;
                                nextRetry = 0;
                                continue;
                            }
                        }
                    }
                    bool got = false;
                    if (cap != null)
                    {
                        try { got = Drain(cap, cap.Buf); }
                        catch (Exception ex)
                        {
                            Log.Warn("Audio " + label + " lost: " + ex.Message);
                            cap.Dispose();
                            cap = null;
                            nextRetry = now + 1000;
                        }
                    }
                    for (int i = apps.Count - 1; i >= 0; i--)
                    {
                        try { if (Drain(apps[i], apps[i].Buf)) { got = true; apps[i].LastData = now; } }
                        catch (Exception ex)
                        {
                            Log.Warn("Audio " + label + ": app " + apps[i].Pid + " lost: " + ex.Message);
                            apps[i].Dispose();
                            apps.RemoveAt(i);
                            planKey = "?";
                            nextPlan = now + 500;
                        }
                    }
                    int frames = cap != null ? cap.Buf.Count / 2 : 0;
                    if (cap == null && apps.Count > 0)
                    {
                        int least = int.MaxValue;
                        foreach (Capture c in apps) if (now - c.LastData < 150) least = Math.Min(least, c.Buf.Count / 2);
                        frames = least == int.MaxValue ? 0 : least;
                    }
                    long expected = clock.ElapsedTicks * Rate / Stopwatch.Frequency;
                    long ahead = written + frames - expected;
                    if (ahead > Rate / 10)
                    {
                        int drop = (int)Math.Min(frames, ahead - Rate / 40);
                        if (cap != null) DropFront(cap.Buf, drop);
                        foreach (Capture c in apps) DropFront(c.Buf, drop);
                        frames -= drop;
                    }
                    else if (written + frames < expected - Rate / 25)
                    {
                        long missing = expected - Rate / 100 - (written + frames);
                        if (!got || frames == 0) frames += (int)Math.Min(missing, Rate);
                    }
                    foreach (Capture c in apps) if (c.Buf.Count / 2 > frames + Rate / 5) DropFront(c.Buf, c.Buf.Count / 2 - frames - Rate / 40);
                    if (frames > 0)
                    {
                        if (mix.Length < frames * 2) mix = new float[frames * 2];
                        Array.Clear(mix, 0, frames * 2);
                        if (cap != null) Take(cap.Buf, mix, frames);
                        foreach (Capture c in apps) Take(c.Buf, mix, frames);
                        float peak = 0;
                        for (int i = 0; i < frames * 2; i++)
                        {
                            float v = mix[i];
                            if (v > 1) v = mix[i] = 1; else if (v < -1) v = mix[i] = -1;
                            float a = v < 0 ? -v : v;
                            if (a > peak) peak = a;
                        }
                        Level = Math.Max(peak, Level * 0.85f);
                        int bytes = frames * 8;
                        if (outBuf.Length < bytes) outBuf = new byte[bytes];
                        Buffer.BlockCopy(mix, 0, outBuf, 0, bytes);
                        pipe.Write(outBuf, 0, bytes);
                        written += frames;
                    }
                    Thread.Sleep(Tick);
                }
            }
            catch (IOException) { }
            catch (ObjectDisposedException) { }
            catch (Exception ex) { if (!stop) Log.Error("Audio " + label + ": " + ex); }
            finally
            {
                if (cap != null) cap.Dispose();
                foreach (Capture c in apps) c.Dispose();
                if (en != null) Marshal.ReleaseComObject(en);
            }
        }

        private static void DropFront(List<float> buf, int frames)
        {
            int n = Math.Min(buf.Count, Math.Max(0, frames) * 2);
            if (n > 0) buf.RemoveRange(0, n);
        }

        private static void Take(List<float> buf, float[] mix, int frames)
        {
            int n = Math.Min(buf.Count, frames * 2);
            for (int i = 0; i < n; i++) mix[i] += buf[i];
            if (n > 0) buf.RemoveRange(0, n);
        }
        private bool Drain(Capture c, List<float> pending)
        {
            bool any = false;
            while (true)
            {
                uint next;
                Check(c.Reader.GetNextPacketSize(out next), "GetNextPacketSize");
                if (next == 0) return any;
                IntPtr data;
                uint frames, flags;
                ulong pos, qpc;
                Check(c.Reader.GetBuffer(out data, out frames, out flags, out pos, out qpc), "GetBuffer");
                try
                {
                    Convert(c, data, (int)frames, (flags & 2) != 0, pending);
                    any = true;
                }
                finally { c.Reader.ReleaseBuffer(frames); }
            }
        }

        private void Convert(Capture c, IntPtr data, int frames, bool silent, List<float> pending)
        {
            int ch = Math.Max(1, c.Channels);
            int bps = c.Bits / 8;
            int stride = ch * bps;
            byte[] raw = null;
            if (!silent)
            {
                raw = new byte[frames * stride];
                Marshal.Copy(data, raw, 0, raw.Length);
            }
            double step = (double)c.SourceRate / Rate;
            for (int f = 0; f < frames; f++)
            {
                float l = 0, r = 0;
                if (!silent)
                {
                    l = Sample(raw, f * stride, c);
                    r = ch > 1 ? Sample(raw, f * stride + bps, c) : l;
                    float gg = gain * c.AppGain;
                    l *= gg;
                    r *= gg;
                    if (l > 1) l = 1; else if (l < -1) l = -1;
                    if (r > 1) r = 1; else if (r < -1) r = -1;
                }
                if (c.SourceRate == Rate)
                {
                    pending.Add(l);
                    pending.Add(r);
                    continue;
                }
                while (c.Phase < 1.0)
                {
                    float t = (float)c.Phase;
                    pending.Add(c.LastL + (l - c.LastL) * t);
                    pending.Add(c.LastR + (r - c.LastR) * t);
                    c.Phase += step;
                }
                c.Phase -= 1.0;
                c.LastL = l;
                c.LastR = r;
            }
        }

        private static float Sample(byte[] raw, int o, Capture c)
        {
            if (c.Float && c.Bits == 32) return BitConverter.ToSingle(raw, o);
            switch (c.Bits)
            {
                case 16: return BitConverter.ToInt16(raw, o) / 32768f;
                case 24: return ((raw[o] << 8 | raw[o + 1] << 16 | raw[o + 2] << 24) >> 8) / 8388608f;
                case 32: return BitConverter.ToInt32(raw, o) / 2147483648f;
                default: return 0f;
            }
        }

        public void Dispose()
        {
            stop = true;
            try { pipe.Dispose(); } catch { }
            try { if ((thread.ThreadState & System.Threading.ThreadState.Unstarted) == 0) thread.Join(1500); } catch { }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace Hindreel
{
    internal static class Ui
    {
        public static Label Text(string text, Font font, Color fore, Color back)
        {
            Label l = new Label();
            l.AutoSize = true;
            l.UseMnemonic = false;
            l.Margin = Padding.Empty;
            l.Padding = Padding.Empty;
            l.Font = font;
            l.ForeColor = fore;
            l.BackColor = back;
            l.Text = text;
            return l;
        }

        public static Label Centered(string text, Font font, Color fore, Color back, int width, int y)
        {
            Label l = Text(text, font, fore, back);
            l.AutoSize = false;
            l.TextAlign = ContentAlignment.TopCenter;
            Size s = TextRenderer.MeasureText(text, font, new Size(Math.Max(1, width - 12), 0), TextFormatFlags.WordBreak | TextFormatFlags.TextBoxControl);
            l.Bounds = new Rectangle(0, y, width, s.Height + 2);
            return l;
        }
    }

    internal class Pane : Panel
    {
        public Pane()
        {
            DoubleBuffered = true;
            SetStyle(ControlStyles.ResizeRedraw, true);
        }
    }

    internal sealed class Card : Pane
    {
        private readonly float sc;
        public readonly List<int> Dividers = new List<int>();

        public Card(float sc)
        {
            this.sc = sc;
            BackColor = Theme.P.Surface;
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            g.Clear(Parent != null ? Parent.BackColor : p.Bg);
            Icons.Smooth(g);
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath path = Icons.Rounded(r, 14 * sc))
            using (SolidBrush br = new SolidBrush(p.Surface))
            using (Pen pen = new Pen(p.Border, Math.Max(1f, sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            g.SmoothingMode = SmoothingMode.None;
            using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(sc))))
                foreach (int y in Dividers) g.DrawLine(pen, (int)(20 * sc), y, Width - (int)(20 * sc), y);
        }
    }

    internal abstract class Painted : Control
    {
        protected readonly float Sc;
        protected bool Hover;

        protected Painted(float sc)
        {
            Sc = sc;
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            Cursor = Cursors.Hand;
        }

        protected int D(float v) { return (int)Math.Round(v * Sc); }

        protected Color Under { get { return Parent != null ? Parent.BackColor : Theme.P.Bg; } }

        protected Graphics Prepare(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Under);
            Icons.Smooth(g);
            return g;
        }

        protected bool ShowRing { get { return Focused && ShowFocusCues; } }

        protected void Ring(Graphics g, RectangleF r, float radius)
        {
            using (GraphicsPath path = Icons.Rounded(r, radius))
            using (Pen pen = new Pen(Color.FromArgb(110, Theme.P.Orange), 2f * Sc))
                g.DrawPath(pen, path);
        }

        protected override void OnMouseEnter(EventArgs e) { Hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { Hover = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
    }

    internal abstract class HoverRow : Painted
    {
        private bool hot;

        protected HoverRow(float sc) : base(sc)
        {
            BackColor = Theme.P.Surface;
        }

        protected bool Hot { get { return hot; } }

        protected override void OnControlAdded(ControlEventArgs e)
        {
            base.OnControlAdded(e);
            e.Control.MouseEnter += delegate { Check(); };
            e.Control.MouseLeave += delegate { Check(); };
        }

        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); Check(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); Check(); }

        private void Check()
        {
            bool now = IsHandleCreated && ClientRectangle.Contains(PointToClient(Cursor.Position));
            if (now == hot) return;
            hot = now;
            BackColor = hot ? Theme.P.Surface2 : Theme.P.Surface;
            Invalidate(true);
        }

        protected void PaintBase(Graphics g)
        {
            g.Clear(Theme.P.Surface);
            Icons.Smooth(g);
            if (!hot) return;
            using (GraphicsPath path = Icons.Rounded(new RectangleF(0, 0, Width - 1, Height - 1), 10 * Sc))
            using (SolidBrush br = new SolidBrush(Theme.P.Surface2))
                g.FillPath(br, path);
        }
    }

    internal sealed class Toggle : Painted
    {
        private bool on;
        public event EventHandler Changed;

        public Toggle(float sc, bool value) : base(sc)
        {
            on = value;
            Size = new Size(D(50), D(30));
        }

        public bool Checked
        {
            get { return on; }
            set { if (on != value) { on = value; Invalidate(); } }
        }

        protected override void OnClick(EventArgs e)
        {
            base.OnClick(e);
            Focus();
            Flip();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) { Flip(); e.Handled = true; }
            base.OnKeyDown(e);
        }

        private void Flip()
        {
            on = !on;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            float m = 3 * Sc;
            RectangleF track = new RectangleF(m, m, Width - 2 * m - 1, Height - 2 * m - 1);
            Color fill = on ? (Hover ? p.OrangeHover : p.Orange) : (Hover ? p.Faint : p.Track);
            using (GraphicsPath path = Icons.Rounded(track, track.Height / 2f))
            using (SolidBrush br = new SolidBrush(fill))
                g.FillPath(br, path);
            float k = track.Height - 6 * Sc;
            float kx = on ? track.Right - 3 * Sc - k : track.X + 3 * Sc;
            using (SolidBrush br = new SolidBrush(on ? Theme.Charcoal : Color.White))
                g.FillEllipse(br, kx, track.Y + 3 * Sc, k, k);
            if (ShowRing) Ring(g, RectangleF.Inflate(track, 2 * Sc, 2 * Sc), track.Height / 2f + 2 * Sc);
        }
    }

    internal sealed class Segmented : Painted
    {
        private readonly string[] items;
        private readonly int[] widths;
        private int selected, hover = -1;
        public event EventHandler Changed;

        public Segmented(float sc, string[] items, int selected) : base(sc)
        {
            this.items = items;
            this.selected = selected;
            widths = new int[items.Length];
            int total = D(8);
            for (int i = 0; i < items.Length; i++)
            {
                widths[i] = TextRenderer.MeasureText(items[i], Fonts.Strong(13.5f * sc), Size.Empty, TextFormatFlags.NoPadding).Width + D(28);
                total += widths[i];
            }
            Size = new Size(total, D(38));
        }

        public int SelectedIndex { get { return selected; } }

        private RectangleF Segment(int i)
        {
            float x = 4 * Sc;
            for (int j = 0; j < i; j++) x += widths[j];
            return new RectangleF(x, 4 * Sc, widths[i], Height - 8 * Sc - 1);
        }

        private int HitTest(Point pt)
        {
            for (int i = 0; i < items.Length; i++) if (Segment(i).Contains(pt)) return i;
            return -1;
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            int h = HitTest(e.Location);
            if (h != hover) { hover = h; Invalidate(); }
            base.OnMouseMove(e);
        }

        protected override void OnMouseLeave(EventArgs e) { hover = -1; base.OnMouseLeave(e); }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            int h = HitTest(e.Location);
            if (h >= 0) Select(h);
        }

        protected override bool IsInputKey(Keys keyData)
        {
            return keyData == Keys.Left || keyData == Keys.Right || base.IsInputKey(keyData);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Left && selected > 0) { Select(selected - 1); e.Handled = true; }
            else if (e.KeyCode == Keys.Right && selected < items.Length - 1) { Select(selected + 1); e.Handled = true; }
            base.OnKeyDown(e);
        }

        private void Select(int i)
        {
            if (i == selected) return;
            selected = i;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF box = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath path = Icons.Rounded(box, 10 * Sc))
            using (SolidBrush br = new SolidBrush(p.Surface2))
            using (Pen pen = new Pen(p.Border, Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            Font f = Fonts.Strong(13.5f * Sc);
            for (int i = 0; i < items.Length; i++)
            {
                RectangleF r = Segment(i);
                Color text = p.Muted;
                if (i == selected)
                {
                    using (GraphicsPath path = Icons.Rounded(r, 7 * Sc))
                    using (SolidBrush br = new SolidBrush(p.Orange))
                        g.FillPath(br, path);
                    text = p.OnOrange;
                }
                else if (i == hover)
                {
                    using (GraphicsPath path = Icons.Rounded(r, 7 * Sc))
                    using (SolidBrush br = new SolidBrush(p.HoverFill))
                        g.FillPath(br, path);
                    text = p.Text;
                }
                TextRenderer.DrawText(g, items[i], f, Rectangle.Round(r), text,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            }
            if (ShowRing) Ring(g, RectangleF.Inflate(box, -1, -1), 10 * Sc);
        }
    }

    internal sealed class PillButton : Painted
    {
        private readonly bool primary;
        public bool Danger;

        public PillButton(float sc, string text, bool primary, EventHandler click) : this(sc, text, primary, click, 40) { }

        public PillButton(float sc, string text, bool primary, EventHandler click, int height) : base(sc)
        {
            this.primary = primary;
            Text = text;
            Font = Fonts.Strong((height < 38 ? 13f : 13.5f) * sc);
            Size s = TextRenderer.MeasureText(text, Font, Size.Empty, TextFormatFlags.NoPadding);
            Size = new Size(s.Width + D(height < 38 ? 28 : 36), D(height));
            if (click != null) Click += click;
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) { OnClick(EventArgs.Empty); e.Handled = true; }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            Color fill = !Enabled ? p.HoverFill : Danger ? (Hover ? ControlPaint.Dark(p.Danger, 0.05f) : p.Danger) : primary ? (Hover ? p.OrangeHover : p.Orange) : (Hover ? p.HoverFill : p.Surface);
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(fill))
            {
                g.FillPath(br, path);
                if (!primary && Enabled) using (Pen pen = new Pen(p.Border, Math.Max(1f, Sc))) g.DrawPath(pen, path);
            }
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, !Enabled ? p.Faint : Danger ? Color.White : primary ? p.OnOrange : p.Text,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 10 * Sc);
        }
    }

    internal sealed class TabPill : Painted
    {
        private readonly bool selected;

        public TabPill(float sc, string text, bool selected) : base(sc)
        {
            this.selected = selected;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Text = text;
            Font = Fonts.Strong(14f * sc);
            Size s = TextRenderer.MeasureText(text, Font, Size.Empty, TextFormatFlags.NoPadding);
            Size = new Size(s.Width + D(26), D(34));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            if (selected || Hover)
            {
                using (GraphicsPath path = Icons.Rounded(r, 9 * Sc))
                using (SolidBrush br = new SolidBrush(selected ? p.OrangeSoft : p.HoverFill))
                    g.FillPath(br, path);
            }
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, selected || Hover ? p.Text : p.Muted,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            if (selected)
            {
                float w = Width * 0.36f;
                using (GraphicsPath bar = Icons.Rounded(new RectangleF((Width - w) / 2f, Height - 4 * Sc, w, 3 * Sc), 1.5f * Sc))
                using (SolidBrush br = new SolidBrush(p.Orange))
                    g.FillPath(br, bar);
            }
        }
    }

    internal sealed class CloseButton : Painted
    {
        public CloseButton(float sc) : base(sc)
        {
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Size = new Size(D(34), D(34));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            if (Hover)
            {
                using (GraphicsPath path = Icons.Rounded(r, 9 * Sc))
                using (SolidBrush br = new SolidBrush(p.HoverFill))
                    g.FillPath(br, path);
            }
            Icons.DrawClose(g, r, Hover ? p.Text : p.Muted, 1.7f * Sc);
        }
    }

    internal sealed class ImageBox : Painted
    {
        private readonly Image image;

        public ImageBox(float sc, Image image) : base(sc)
        {
            this.image = image;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Cursor = Cursors.Default;
            Size = image.Size;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            g.DrawImage(image, 0, 0, image.Width, image.Height);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) image.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class NovaLink : Painted
    {
        private readonly Image nova;
        private readonly string title, sub;

        public NovaLink(float sc, string title, string sub) : base(sc)
        {
            this.title = title;
            this.sub = sub;
            try
            {
                string f = System.IO.Path.Combine(Program.AssetsDir, "nova.png");
                if (System.IO.File.Exists(f)) nova = Image.FromStream(new System.IO.MemoryStream(System.IO.File.ReadAllBytes(f)));
            }
            catch { nova = null; }
            AccessibleName = "novafox.fr";
            int tw = Math.Max(TextRenderer.MeasureText(title, Fonts.Strong(14.5f * sc), Size.Empty, TextFormatFlags.NoPadding).Width,
                TextRenderer.MeasureText(sub, Fonts.Body(12.5f * sc), Size.Empty, TextFormatFlags.NoPadding).Width);
            Size = new Size(D(14) + D(36) + D(12) + tw + D(22), D(62));
            Click += delegate { Program.OpenPath("https://novafox.fr"); };
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) { OnClick(EventArgs.Empty); e.Handled = true; }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath path = Icons.Rounded(r, 14 * Sc))
            using (SolidBrush br = new SolidBrush(Hover ? p.Surface2 : p.Surface))
            using (Pen pen = new Pen(Hover ? p.Orange : p.Border, Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            RectangleF ib = new RectangleF(D(14), (Height - D(36)) / 2f, D(36), D(36));
            if (nova != null)
            {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(nova, ib);
            }
            int tx = (int)ib.Right + D(12);
            TextRenderer.DrawText(g, title, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(11), Width - tx - D(10), D(22)), p.Text,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter);
            TextRenderer.DrawText(g, sub, Fonts.Body(12.5f * Sc), new Rectangle(tx, D(32), Width - tx - D(10), D(20)), p.Muted,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 14 * Sc);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && nova != null) nova.Dispose();
            base.Dispose(disposing);
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Threading;
using System.Windows.Forms;

namespace Hindreel
{
    internal static class DevTools
    {
        public static int SelfTest(string mode)
        {
            if (mode == "install") return InstallTest();
            if (mode == "recover") { foreach (string dir in Hindreel.Recording.Leftovers(Settings.Load().ClipFolder)) { ClipResult rc = Hindreel.Recording.Recover(dir, Settings.Load().ClipFolder); Console.WriteLine("Recovered: " + (rc.Error ?? rc.Path) + " " + rc.Seconds.ToString("0.0") + " s"); } return 0; }
            Settings cfg = Settings.Load();
            if (mode.Contains("mic")) cfg.Mic = true;
            if (mode.Contains("nosys")) cfg.SystemAudio = false;
            if (mode.Contains("split")) cfg.SeparateTracks = true;
            if (mode.Contains("720")) cfg.Resolution = "720";
            if (mode.Contains("cpu")) cfg.Encoder = "cpu";
            if (mode.Contains("30fps")) cfg.Fps = 30;
            if (mode.Contains("window")) { cfg.CaptureMode = "window"; cfg.WindowExe = Environment.GetEnvironmentVariable("HINDREEL_WINDOW") ?? "notepad.exe"; }
            int wait = mode.Contains("long") ? 20 : 8;
            Console.WriteLine("FFmpeg: " + Ffmpeg.Exe + " " + Ffmpeg.Version);
            foreach (ScreenInfo s in Screens.List())
                Console.WriteLine("Screen " + s.Device + " adapter " + s.Adapter + " output " + s.Output + " " + s.Width + "x" + s.Height + " " + s.AdapterName);
            foreach (AudioDevice d in AudioDevices.List(AudioDevices.Render)) Console.WriteLine("Render: " + d.Name);
            foreach (AudioDevice d in AudioDevices.List(AudioDevices.Capture)) Console.WriteLine("Capture: " + d.Name);
            Recorder rec = new Recorder();
            rec.KeepSeconds = 30;
            Stopwatch sw = Stopwatch.StartNew();
            rec.Restart(cfg);
            while (rec.State != RecState.Running && sw.ElapsedMilliseconds < 30000)
            {
                Thread.Sleep(100);
                if (rec.State == RecState.Failed) { Console.WriteLine("FAILED: " + rec.Error); }
            }
            Console.WriteLine("State " + rec.State + " after " + sw.ElapsedMilliseconds + " ms, encoder " + rec.EncoderName + ", " + rec.Detail);
            if (rec.State != RecState.Running) { rec.Dispose(); return 1; }
            Process me = Process.GetCurrentProcess();
            TimeSpan cpu0 = me.TotalProcessorTime;
            for (int i = 0; i < wait; i++)
            {
                Thread.Sleep(1000);
                if (mode.Contains("window")) Console.WriteLine("window missing=" + rec.WindowMissing + " " + rec.Detail);
                Console.WriteLine(string.Format("t={0}s buffered={1:0.0}s mem={2}KB sys={3:0.00} mic={4:0.00}", i + 1, rec.BufferedSeconds, rec.MemoryBytes / 1024, rec.SystemLevel, rec.MicLevel));
            }
            me.Refresh();
            Console.WriteLine("Host CPU over " + wait + " s: " + ((me.TotalProcessorTime - cpu0).TotalMilliseconds / (wait * 10.0 * Environment.ProcessorCount)).ToString("0.00") + " %");
            string folder = Path.Combine(Program.DataDir, "selftest-clips");
            if (mode.Contains("record"))
            {
                Console.WriteLine("Start: " + (rec.StartRecording(folder, "mp4", "RecTest") ?? "ok"));
                Thread.Sleep(4000);
                rec.PauseRecording(true);
                Thread.Sleep(2000);
                rec.PauseRecording(false);
                rec.Restart(cfg);
                sw.Restart();
                while (rec.State != RecState.Running && sw.ElapsedMilliseconds < 20000) Thread.Sleep(100);
                Thread.Sleep(3000);
                Console.WriteLine("Recorded " + rec.Rec.Seconds.ToString("0.0") + " s, " + rec.Rec.Bytes / 1024 + " KB, parts " + rec.Rec.Parts.Count + ", free " + Space.Free(folder) / 1048576 + " MB on " + Space.Drive(folder));
                ClipResult rr = rec.StopRecording();
                Console.WriteLine("Recording: " + (rr.Error ?? rr.Path) + " " + rr.Seconds.ToString("0.0") + " s " + rr.Bytes / 1024 + " KB");
                Console.WriteLine("Leftovers: " + Hindreel.Recording.Leftovers(folder).Count);
                Console.WriteLine("Space message: " + Space.Message(folder));
            }            ClipResult r = rec.Save(5, folder, mode.Contains("mkv") ? "mkv" : "mp4", ActiveApp.Name() ?? "Test");
            Console.WriteLine("Save: " + (r.Error ?? r.Path) + " " + r.Seconds.ToString("0.0") + " s " + r.Bytes / 1024 + " KB");
            if (mode.Contains("restart"))
            {
                rec.Restart(cfg);
                sw.Restart();
                while (rec.State != RecState.Running && sw.ElapsedMilliseconds < 20000) Thread.Sleep(100);
                Thread.Sleep(3000);
                ClipResult r2 = rec.Save(20, folder, "mp4", "Restart");
                Console.WriteLine("Save across restart: " + (r2.Error ?? r2.Path) + " " + r2.Seconds.ToString("0.0") + " s");
            }
            rec.Dispose();
            return r.Error == null ? 0 : 2;
        }

        private static int InstallTest()
        {
            if (!Program.Test) { Console.WriteLine("Needs HINDREEL_HOME"); return 1; }
            string target = Install.DefaultTarget;
            string script = Install.CopyTo(target);
            Install.Register(target, script);
            Install.Shortcuts(true, true, script, target);
            Startup.Set(true);
            Console.WriteLine("Script: " + script + " exists " + File.Exists(script));
            Console.WriteLine("Cmd: " + File.Exists(Path.Combine(target, "Hindreel.cmd")) + " assets: " + Directory.Exists(Path.Combine(target, "assets")));
            Console.WriteLine("Registered: " + Install.InstalledFolder);
            Console.WriteLine("Desktop: " + File.Exists(Install.DesktopPath) + " Menu: " + File.Exists(Install.StartMenuPath) + " Startup: " + Startup.IsSet());
            Install.Uninstall();
            Console.WriteLine("After uninstall registered: " + (Install.InstalledFolder ?? "none") + " Desktop: " + File.Exists(Install.DesktopPath) + " Menu: " + File.Exists(Install.StartMenuPath) + " Startup: " + Startup.IsSet());
            return 0;
        }

        public static void Render(string dir)
        {
            Directory.CreateDirectory(dir);
            try { Application.EnableVisualStyles(); } catch { }
            TrayApp app = new TrayApp(false, true);
            Program.App = app;
            string[] themes = { "light", "dark" };
            string[] langs = { "en", "fr" };
            foreach (string theme in themes)
            {
                Theme.Apply(theme);
                foreach (string lang in langs)
                {
                    L.Lang = lang;
                    app.Cfg.Language = lang;
                    app.Cfg.Theme = theme;
                    string pre = Path.Combine(dir, theme + "-" + lang + "-");
                    app.FakeState = RecState.Running;
                    Shot(app, MainForm.PageHome, 0, pre + "home.png");
                    Shot(app, MainForm.PageShortcuts, 0, pre + "shortcuts.png");
                    for (int s = 0; s < 4; s++) Shot(app, MainForm.PageSettings, s, pre + "settings-" + s + ".png");
                    Shot(app, MainForm.PageAbout, 0, pre + "about.png");
                    Shot(app, MainForm.PageEdit, 0, pre + "edit.png");
                    app.FakeState = RecState.NoFfmpeg;
                    Shot(app, MainForm.PageHome, 0, pre + "home-noffmpeg.png");
                    app.FakeState = RecState.Paused;
                    Shot(app, MainForm.PageHome, 0, pre + "home-paused.png");
                    app.FakeState = RecState.Running;
                    app.FakeRecording = 1;
                    Shot(app, MainForm.PageHome, 0, pre + "home-rec.png");
                    app.FakeRecording = 2;
                    Shot(app, MainForm.PageHome, 0, pre + "home-recpaused.png");
                    app.FakeRecording = 0;
                    app.Cfg.CaptureMode = "window";
                    app.Cfg.WindowExe = "Valorant.exe";
                    app.Cfg.WindowName = "Valorant";
                    Shot(app, MainForm.PageSettings, 1, pre + "settings-window.png");
                    app.Cfg.CaptureMode = "screen";
                    Shot(app, MainForm.PageHome, 0, pre + "hover-home.png", true);
                    Shot(app, MainForm.PageShortcuts, 0, pre + "hover-shortcuts.png", true);
                    for (int s = 0; s < 4; s++) Shot(app, MainForm.PageSettings, s, pre + "hover-settings-" + s + ".png", true);
                    Shot(app, MainForm.PageAbout, 0, pre + "hover-about.png", true);
                    using (Form d = AppSounds.Build(1f, app, AppSounds.Sample())) { ForceHover(d); Snap(d, pre + "hover-appsounds.png"); }                    using (Bitmap b = Osd.Render(L.F("osdSaved", "30 s"), true, 1.5f)) b.Save(pre + "osd.png", ImageFormat.Png);
                    using (Bitmap b = Osd.Render(L.T("osdFailed"), false, 1.5f)) b.Save(pre + "osd-failed.png", ImageFormat.Png);
                    using (WelcomeForm w = new WelcomeForm(app.Cfg)) Snap(w, pre + "welcome.png");
                    using (Form d = AppSounds.Build(1f, app, AppSounds.Sample())) Snap(d, pre + "appsounds.png");
                    using (Form d = AppSounds.Build(1f, app, new List<AppSoundItem>())) Snap(d, pre + "appsounds-empty.png");
                    using (Form d = Dialogs.Build(null, L.T("uninstallTitle"), L.F("uninstallAsk", app.Cfg.ClipFolder), L.T("uninstall"), L.T("cancel"), true)) Snap(d, pre + "dialog.png");
                }
            }
            int[] sizes = { 16, 20, 24, 32, 48, 64, 128 };
            Mark[] marks = { Mark.Ready, Mark.Saving, Mark.Off, Mark.Problem, Mark.Recording, Mark.RecPaused };
            using (Bitmap sheet = new Bitmap(360, marks.Length * 140))
            using (Graphics g = Graphics.FromImage(sheet))
            {
                g.Clear(Color.FromArgb(200, 200, 200));
                for (int m = 0; m < marks.Length; m++)
                {
                    int x = 4;
                    foreach (int s in sizes)
                    {
                        using (Bitmap b = Icons.App(s, marks[m])) g.DrawImage(b, x, m * 140 + 4, s, s);
                        x += s + 4;
                    }
                }
                sheet.Save(Path.Combine(dir, "icons.png"), ImageFormat.Png);
            }
        }

        private static void Shot(TrayApp app, int page, int sub, string path)
        {
            Shot(app, page, sub, path, false);
        }

        private static void Shot(TrayApp app, int page, int sub, string path, bool hover)
        {
            using (MainForm f = new MainForm(app, page))
            {
                f.SettingsSection = sub;
                f.Rebuild();
                if (hover) ForceHover(f);
                Snap(f, path);
            }
        }

        private static void ForceHover(Control root)
        {
            System.Reflection.BindingFlags bf = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            foreach (Control c in root.Controls)
            {
                for (Type t = c.GetType(); t != null; t = t.BaseType)
                {
                    if (t == typeof(Painted)) t.GetField("Hover", bf).SetValue(c, true);
                    if (t == typeof(HoverRow))
                    {
                        t.GetField("hot", bf).SetValue(c, true);
                        c.BackColor = Theme.P.Surface2;
                    }
                }
                c.Invalidate();
                ForceHover(c);
            }
        }

        private static void Snap(Form f, string path)
        {
            f.StartPosition = FormStartPosition.Manual;
            f.Location = new Point(-30000, -30000);
            f.Show();
            Application.DoEvents();
            Application.DoEvents();
            using (Bitmap b = new Bitmap(f.Width, f.Height))
            {
                f.DrawToBitmap(b, new Rectangle(0, 0, f.Width, f.Height));
                b.Save(path, ImageFormat.Png);
            }
            f.Hide();
        }
    }
}
'@,
@'
using System;
using System.Drawing;
using System.Windows.Forms;

namespace Hindreel
{
    internal static class Dialogs
    {
        public static bool Confirm(IWin32Window owner, string title, string text, string action, bool danger)
        {
            using (Form f = Build(owner, title, text, action, L.T("cancel"), danger))
            {
                if (owner == null) { f.StartPosition = FormStartPosition.CenterScreen; f.ShowInTaskbar = true; }
                return f.ShowDialog(owner) == DialogResult.OK;
            }
        }

        public static void Info(IWin32Window owner, string title, string text)
        {
            using (Form f = Build(owner, title, text, "OK", null, false))
            {
                if (owner == null) { f.StartPosition = FormStartPosition.CenterScreen; f.ShowInTaskbar = true; }
                f.ShowDialog(owner);
            }
        }

        public static Form Build(IWin32Window owner, string title, string text, string action, string cancel, bool danger)
        {
            MonitorInfo m = Monitors.AtCursor();
            float sc = m == null ? 1f : m.Dpi / 96f;
            Func<float, int> D = delegate(float v) { return (int)Math.Round(v * sc); };
            Palette p = Theme.P;
            Form f = new DialogShell();
            f.Text = "Hindreel";
            f.BackColor = p.Bg;
            f.Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            int w = D(440), pad = D(26);
            Label t = Ui.Text(title, Fonts.Head(19f * sc), p.Text, p.Bg);
            t.Location = new Point(pad, D(24));
            t.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(t);
            Label b = Ui.Text(text, Fonts.Body(14f * sc), p.Muted, p.Bg);
            b.Location = new Point(pad, t.Top + t.PreferredHeight + D(10));
            b.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(b);
            int y = b.Top + b.PreferredHeight + D(26);
            PillButton ok = new PillButton(sc, action, true, delegate { f.DialogResult = DialogResult.OK; f.Close(); });
            if (danger) ok.Danger = true;
            ok.Location = new Point(w - pad - ok.Width, y);
            f.Controls.Add(ok);
            if (cancel != null)
            {
                PillButton no = new PillButton(sc, cancel, false, delegate { f.DialogResult = DialogResult.Cancel; f.Close(); });
                no.Location = new Point(ok.Left - D(10) - no.Width, y);
                f.Controls.Add(no);
            }
            f.ClientSize = new Size(w, ok.Bottom + D(24));
            f.StartPosition = owner == null ? FormStartPosition.CenterScreen : FormStartPosition.CenterParent;
            f.ActiveControl = ok;
            return f;
        }
    }

    internal class DialogShell : Form
    {
        public DialogShell()
        {
            FormBorderStyle = FormBorderStyle.None;
            AutoScaleMode = AutoScaleMode.None;
            ShowInTaskbar = false;
            KeyPreview = true;
            DoubleBuffered = true;
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ClassStyle |= 0x20000;
                return cp;
            }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            Frame.Apply(Handle);
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.Escape) { DialogResult = DialogResult.Cancel; Close(); return true; }
            return base.ProcessCmdKey(ref msg, keyData);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button != MouseButtons.Left) return;
            Native.ReleaseCapture();
            Native.SendMessage(Handle, Native.WM_NCLBUTTONDOWN, new IntPtr(Native.HTCAPTION), IntPtr.Zero);
        }
    }

    internal static class Frame
    {
        public static void Apply(IntPtr hwnd)
        {
            try
            {
                int round = 2;
                Native.DwmSetWindowAttribute(hwnd, 33, ref round, 4);
                Color c = Theme.P.Border;
                int colorRef = c.R | (c.G << 8) | (c.B << 16);
                Native.DwmSetWindowAttribute(hwnd, 34, ref colorRef, 4);
            }
            catch { }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Text;
using System.Threading;

namespace Hindreel
{
    internal static class Ffmpeg
    {
        public const string DownloadUrl = "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip";
        private static string version;
        private static Dictionary<string, bool> encoders;

        public static string Bundled { get { return Path.Combine(Path.Combine(Program.AppRoot, "ffmpeg"), "ffmpeg.exe"); } }

        public static string LocalPath { get { return Path.Combine(Path.Combine(Program.DataDir, "ffmpeg"), "ffmpeg.exe"); } }

        public static string Exe
        {
            get
            {
                string custom = Program.App != null ? Program.App.Cfg.FfmpegPath : null;
                if (!string.IsNullOrEmpty(custom) && File.Exists(custom)) return custom;
                if (Program.IsExe && File.Exists(Bundled)) return Bundled;
                if (File.Exists(LocalPath)) return LocalPath;
                string env = Environment.GetEnvironmentVariable("PATH") ?? "";
                foreach (string dir in env.Split(';'))
                {
                    try
                    {
                        if (dir.Trim().Length == 0) continue;
                        string p = Path.Combine(dir.Trim().Trim('"'), "ffmpeg.exe");
                        if (File.Exists(p)) return p;
                    }
                    catch { }
                }
                return null;
            }
        }

        public static bool Ready { get { return Exe != null; } }

        public static void Forget()
        {
            version = null;
            encoders = null;
        }

        public static string Version
        {
            get
            {
                if (version != null) return version;
                string exe = Exe;
                if (exe == null) return null;
                string outp = Run(exe, "-hide_banner -version", 8000);
                string v = "";
                if (outp != null)
                {
                    int i = outp.IndexOf("ffmpeg version ");
                    if (i >= 0)
                    {
                        v = outp.Substring(i + 15);
                        int sp = v.IndexOfAny(new[] { ' ', '\r', '\n' });
                        if (sp > 0) v = v.Substring(0, sp);
                        int dash = v.IndexOf("-essentials");
                        if (dash < 0) dash = v.IndexOf("-full");
                        if (dash > 0) v = v.Substring(0, dash);
                        if (v.Length > 1 && v[0] == 'n' && char.IsDigit(v[1])) { v = v.Substring(1); int d2 = v.IndexOf('-'); if (d2 > 0) v = v.Substring(0, d2); }
                    }
                }
                version = v;
                return v;
            }
        }

        public static bool HasFilter(string name)
        {
            lock (typeof(Ffmpeg))
            {
                if (encoders == null) encoders = new Dictionary<string, bool>();
                bool ok;
                if (encoders.TryGetValue("filter:" + name, out ok)) return ok;
                string exe = Exe;
                if (exe == null) return false;
                StringBuilder err = new StringBuilder();
                ok = RunCode(exe, "-hide_banner -h filter=" + name, 10000, err) == 0 && !err.ToString().Contains("Unknown filter");
                encoders["filter:" + name] = ok;
                return ok;
            }
        }

        public static bool HasEncoder(string name)
        {
            lock (typeof(Ffmpeg))
            {
                if (encoders == null) encoders = new Dictionary<string, bool>();
                bool ok;
                if (encoders.TryGetValue(name, out ok)) return ok;
                string exe = Exe;
                if (exe == null) return false;
                StringBuilder err = new StringBuilder();
                int code = RunCode(exe, "-hide_banner -loglevel error -f lavfi -i color=c=black:s=1280x720:r=30 -frames:v 3 -pix_fmt nv12 -c:v " + name + (name == "h264_mf" ? " -hw_encoding 1" : "") + " -f null -", 15000, err);
                ok = code == 0;
                encoders[name] = ok;
                Log.Info("Encoder " + name + (ok ? " works" : " not available"));
                return ok;
            }
        }

        public static string Run(string exe, string args, int timeout)
        {
            StringBuilder sb = new StringBuilder();
            RunCode(exe, args, timeout, sb);
            return sb.ToString();
        }

        public static int RunCode(string exe, string args, int timeout, StringBuilder output)
        {
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(exe, args);
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                psi.RedirectStandardInput = true;
                using (Process p = new Process())
                {
                    p.StartInfo = psi;
                    object gate = new object();
                    DataReceivedEventHandler h = delegate(object s, DataReceivedEventArgs e)
                    {
                        if (e.Data == null) return;
                        lock (gate) if (output != null && output.Length < 200000) output.AppendLine(e.Data);
                    };
                    p.OutputDataReceived += h;
                    p.ErrorDataReceived += h;
                    p.Start();
                    p.BeginOutputReadLine();
                    p.BeginErrorReadLine();
                    p.StandardInput.Close();
                    if (!p.WaitForExit(timeout))
                    {
                        try { p.Kill(); } catch { }
                        return -2;
                    }
                    p.WaitForExit();
                    return p.ExitCode;
                }
            }
            catch (Win32Exception ex)
            {
                Log.Warn("Could not run " + exe + ": " + ex.Message + " (" + ex.NativeErrorCode + ")");
                if (output != null) output.Append(ex.Message);
                return ex.NativeErrorCode == 4551 || ex.NativeErrorCode == 1260 ? -4 : -3;
            }
        }

        public static bool Blocked(string exe)
        {
            int code = RunCode(exe, "-hide_banner -version", 8000, null);
            return code == -4;
        }

        public static void Download(Action<double> progress, CancellationToken cancel)
        {
            string dir = Path.Combine(Program.DataDir, "ffmpeg");
            Directory.CreateDirectory(dir);
            string zip = Path.Combine(dir, "download.zip.tmp");
            try
            {
                ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
                HttpWebRequest req = (HttpWebRequest)WebRequest.Create(DownloadUrl);
                req.UserAgent = "Hindreel/" + Program.Version;
                req.Timeout = 30000;
                req.ReadWriteTimeout = 30000;
                using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                using (Stream s = resp.GetResponseStream())
                using (FileStream f = File.Create(zip))
                {
                    long total = resp.ContentLength, done = 0;
                    byte[] buf = new byte[1 << 16];
                    int n;
                    while ((n = s.Read(buf, 0, buf.Length)) > 0)
                    {
                        if (cancel.IsCancellationRequested) throw new OperationCanceledException();
                        f.Write(buf, 0, n);
                        done += n;
                        if (total > 0 && progress != null) progress(0.95 * done / total);
                    }
                }
                InstallFromZip(zip);
                if (progress != null) progress(1);
            }
            finally
            {
                try { File.Delete(zip); } catch { }
            }
        }

        public static void InstallFromZip(string zip)
        {
            string dir = Path.Combine(Program.DataDir, "ffmpeg");
            Directory.CreateDirectory(dir);
            bool found = false;
            using (ZipArchive a = ZipFile.OpenRead(zip))
            {
                foreach (ZipArchiveEntry e in a.Entries)
                {
                    string name = e.Name.ToLowerInvariant();
                    if (name == "ffmpeg.exe" && e.FullName.Replace('\\', '/').Contains("/bin/"))
                    {
                        string tmp = LocalPath + ".tmp";
                        e.ExtractToFile(tmp, true);
                        if (File.Exists(LocalPath)) File.Delete(LocalPath);
                        File.Move(tmp, LocalPath);
                        found = true;
                    }
                    else if (name == "license" || name == "readme.txt")
                    {
                        try { e.ExtractToFile(Path.Combine(dir, name == "license" ? "LICENSE.txt" : "README.txt"), true); } catch { }
                    }
                }
            }
            if (!found) throw new InvalidDataException("ffmpeg.exe was not found in the download.");
            Forget();
            Log.Info("FFmpeg installed: " + LocalPath);
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class HotkeySpec
    {
        public Keys Key;
        public bool Ctrl, Alt, Shift, Win;

        public bool IsEmpty { get { return Key == Keys.None; } }

        public HotkeySpec Clone() { return (HotkeySpec)MemberwiseClone(); }

        public uint Modifiers
        {
            get
            {
                uint m = 0;
                if (Ctrl) m |= Native.MOD_CONTROL;
                if (Alt) m |= Native.MOD_ALT;
                if (Shift) m |= Native.MOD_SHIFT;
                if (Win) m |= Native.MOD_WIN;
                return m;
            }
        }

        public string Serialize()
        {
            if (IsEmpty) return "";
            List<string> parts = new List<string>();
            if (Ctrl) parts.Add("Ctrl");
            if (Alt) parts.Add("Alt");
            if (Shift) parts.Add("Shift");
            if (Win) parts.Add("Win");
            parts.Add(Key.ToString());
            return string.Join("+", parts.ToArray());
        }

        public static HotkeySpec Parse(string text)
        {
            HotkeySpec h = new HotkeySpec();
            if (string.IsNullOrEmpty(text)) return h;
            foreach (string raw in text.Split('+'))
            {
                string part = raw.Trim();
                switch (part.ToLowerInvariant())
                {
                    case "ctrl": h.Ctrl = true; break;
                    case "alt": h.Alt = true; break;
                    case "shift": h.Shift = true; break;
                    case "win": h.Win = true; break;
                    default:
                        Keys k;
                        if (Enum.TryParse(part, true, out k)) h.Key = k;
                        break;
                }
            }
            return h;
        }

        public string Display()
        {
            if (IsEmpty) return L.T("none");
            List<string> parts = new List<string>();
            if (Ctrl) parts.Add("Ctrl");
            if (Alt) parts.Add("Alt");
            if (Shift) parts.Add(L.T("keyShift"));
            if (Win) parts.Add("Win");
            parts.Add(KeyName(Key));
            return string.Join("\u00A0+\u00A0", parts.ToArray()).Replace(' ', '\u00A0');
        }

        public static string KeyName(Keys k)
        {
            if (k >= Keys.D0 && k <= Keys.D9) return ((int)(k - Keys.D0)).ToString();
            if (k >= Keys.NumPad0 && k <= Keys.NumPad9) return "Num " + (int)(k - Keys.NumPad0);
            switch (k)
            {
                case Keys.Space: return L.T("keySpace");
                case Keys.Return: return "Enter";
                case Keys.PageUp: return "Page Up";
                case Keys.PageDown: return "Page Down";
                case Keys.Escape: return "Esc";
                case Keys.Back: return "Backspace";
                case Keys.Delete: return "Del";
                case Keys.Insert: return "Ins";
                case Keys.Oemcomma: return ",";
                case Keys.OemPeriod: return ".";
                case Keys.OemMinus: return "-";
                case Keys.Oemplus: return "=";
                case Keys.Multiply: return "Num *";
                case Keys.Add: return "Num +";
                case Keys.Subtract: return "Num -";
                case Keys.Divide: return "Num /";
                case Keys.Scroll: return "Scroll Lock";
                case Keys.Pause: return "Pause";
                default: return k.ToString();
            }
        }
    }


    internal sealed class HotkeyWindow : NativeWindow, IDisposable
    {
        private readonly List<int> ids = new List<int>();
        public event Action<int> Pressed;

        public HotkeyWindow()
        {
            CreateHandle(new CreateParams());
        }

        public bool Register(int id, HotkeySpec h)
        {
            if (h == null || h.IsEmpty) return true;
            bool ok = Native.RegisterHotKey(Handle, id, h.Modifiers | Native.MOD_NOREPEAT, (uint)h.Key);
            if (ok) ids.Add(id);
            return ok;
        }

        public void Clear()
        {
            foreach (int id in ids) Native.UnregisterHotKey(Handle, id);
            ids.Clear();
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == Native.WM_HOTKEY)
            {
                Action<int> a = Pressed;
                if (a != null)
                {
                    try { a(m.WParam.ToInt32()); }
                    catch (Exception ex) { Log.Error("Shortcut: " + ex); }
                }
                return;
            }
            base.WndProc(ref m);
        }

        public void Dispose()
        {
            Clear();
            DestroyHandle();
        }
    }
}
'@,
@'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace Hindreel
{
    internal enum Mark { Off, Ready, Saving, Problem, Recording, RecPaused }

    internal enum Glyphs { Play, Pause, Folder, Trash, Plus, Chevron, Mic, Speaker, Muted, Check, Edit, Keyboard, Film, Clock }

    internal static class Icons
    {
        public static readonly Color Teal = Color.FromArgb(255, 0x52, 0x7C, 0x82);

        public static GraphicsPath Rounded(RectangleF r, float radius)
        {
            GraphicsPath p = new GraphicsPath();
            float d = Math.Min(radius * 2, Math.Min(r.Width, r.Height));
            if (d <= 0.5f) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        public static void Smooth(Graphics g)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        }

        public static Bitmap App(int size, Mark mark)
        {
            Bitmap b = new Bitmap(size, size, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(b))
            {
                Smooth(g);
                g.Clear(Color.Transparent);
                float s = size;
                using (GraphicsPath bg = Rounded(new RectangleF(0, 0, s, s), s * 0.22f))
                using (SolidBrush br = new SolidBrush(Theme.Charcoal))
                    g.FillPath(br, bg);
                DrawReel(g, new RectangleF(0, 0, s, s), mark);
            }
            return b;
        }

        public static void DrawReel(Graphics g, RectangleF box, Mark mark)
        {
            float s = Math.Min(box.Width, box.Height);
            float cx = box.X + box.Width / 2f, cy = box.Y + box.Height / 2f;
            Color arc = mark == Mark.Off ? Theme.Grey : Theme.Orange;
            Color dot = mark == Mark.Off ? Theme.Grey : mark == Mark.Problem ? Color.FromArgb(0xE3, 0x6A, 0x6A) : Teal;
            float stroke = Math.Max(1.4f, s * 0.085f);
            float r = s * 0.29f;
            RectangleF ring = new RectangleF(cx - r, cy - r, 2 * r, 2 * r);
            using (Pen pen = new Pen(arc, stroke))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Flat;
                g.DrawArc(pen, ring, -60, 290);
            }
            double end = -60 * Math.PI / 180.0;
            float ex = cx + r * (float)Math.Cos(end), ey = cy + r * (float)Math.Sin(end);
            float ah = s * 0.16f;
            PointF[] head =
            {
                new PointF(ex - ah * 0.9f, ey - ah * 0.15f),
                new PointF(ex + ah * 0.35f, ey - ah * 0.75f),
                new PointF(ex + ah * 0.45f, ey + ah * 0.6f)
            };
            using (SolidBrush br = new SolidBrush(arc)) g.FillPolygon(br, head);
            bool recMark = mark == Mark.Recording || mark == Mark.RecPaused;
            float d = s * (mark == Mark.Saving ? 0.26f : recMark ? 0.3f : 0.2f);
            if (recMark) dot = mark == Mark.Recording ? Color.FromArgb(0xE5, 0x48, 0x48) : Theme.Grey;
            using (SolidBrush br = new SolidBrush(mark == Mark.Saving ? Theme.Orange : dot))
                g.FillEllipse(br, cx - d / 2f, cy - d / 2f, d, d);
        }

        public static Icon MakeIcon(int size, Mark mark)
        {
            using (Bitmap bmp = App(size, mark))
            {
                IntPtr h = bmp.GetHicon();
                try
                {
                    using (Icon tmp = Icon.FromHandle(h)) return (Icon)tmp.Clone();
                }
                finally { Native.DestroyIcon(h); }
            }
        }

        public static void DrawClose(Graphics g, RectangleF r, Color c, float width)
        {
            float d = r.Width * 0.22f;
            float cx = r.X + r.Width / 2f, cy = r.Y + r.Height / 2f;
            using (Pen pen = new Pen(c, width))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                g.DrawLine(pen, cx - d, cy - d, cx + d, cy + d);
                g.DrawLine(pen, cx + d, cy - d, cx - d, cy + d);
            }
        }

        public static void Draw(Graphics g, Glyphs glyph, RectangleF r, Color c, float stroke)
        {
            Smooth(g);
            float s = Math.Min(r.Width, r.Height);
            float x = r.X + (r.Width - s) / 2f, y = r.Y + (r.Height - s) / 2f;
            using (Pen pen = new Pen(c, stroke))
            using (SolidBrush br = new SolidBrush(c))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                switch (glyph)
                {
                    case Glyphs.Play:
                        {
                            PointF[] t = { new PointF(x + s * 0.3f, y + s * 0.2f), new PointF(x + s * 0.8f, y + s * 0.5f), new PointF(x + s * 0.3f, y + s * 0.8f) };
                            using (GraphicsPath p = new GraphicsPath())
                            {
                                p.AddPolygon(t);
                                g.FillPath(br, p);
                                g.DrawPath(pen, p);
                            }
                            break;
                        }
                    case Glyphs.Pause:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.25f, y + s * 0.2f, s * 0.17f, s * 0.6f), s * 0.05f)) g.FillPath(br, p);
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.58f, y + s * 0.2f, s * 0.17f, s * 0.6f), s * 0.05f)) g.FillPath(br, p);
                        break;
                    case Glyphs.Folder:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddLine(x + s * 0.12f, y + s * 0.78f, x + s * 0.12f, y + s * 0.24f);
                            p.AddLine(x + s * 0.12f, y + s * 0.24f, x + s * 0.4f, y + s * 0.24f);
                            p.AddLine(x + s * 0.4f, y + s * 0.24f, x + s * 0.48f, y + s * 0.33f);
                            p.AddLine(x + s * 0.48f, y + s * 0.33f, x + s * 0.88f, y + s * 0.33f);
                            p.AddLine(x + s * 0.88f, y + s * 0.33f, x + s * 0.88f, y + s * 0.78f);
                            p.CloseFigure();
                            g.DrawPath(pen, p);
                        }
                        break;
                    case Glyphs.Trash:
                        g.DrawLine(pen, x + s * 0.18f, y + s * 0.27f, x + s * 0.82f, y + s * 0.27f);
                        g.DrawLine(pen, x + s * 0.4f, y + s * 0.15f, x + s * 0.6f, y + s * 0.15f);
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddLine(x + s * 0.27f, y + s * 0.27f, x + s * 0.32f, y + s * 0.85f);
                            p.AddLine(x + s * 0.32f, y + s * 0.85f, x + s * 0.68f, y + s * 0.85f);
                            p.AddLine(x + s * 0.68f, y + s * 0.85f, x + s * 0.73f, y + s * 0.27f);
                            g.DrawPath(pen, p);
                        }
                        break;
                    case Glyphs.Plus:
                        g.DrawLine(pen, x + s * 0.5f, y + s * 0.2f, x + s * 0.5f, y + s * 0.8f);
                        g.DrawLine(pen, x + s * 0.2f, y + s * 0.5f, x + s * 0.8f, y + s * 0.5f);
                        break;
                    case Glyphs.Chevron:
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.28f, y + s * 0.4f), new PointF(x + s * 0.5f, y + s * 0.62f), new PointF(x + s * 0.72f, y + s * 0.4f) });
                        break;
                    case Glyphs.Check:
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.2f, y + s * 0.52f), new PointF(x + s * 0.42f, y + s * 0.73f), new PointF(x + s * 0.8f, y + s * 0.3f) });
                        break;
                    case Glyphs.Mic:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.37f, y + s * 0.12f, s * 0.26f, s * 0.46f), s * 0.13f)) g.DrawPath(pen, p);
                        g.DrawArc(pen, x + s * 0.24f, y + s * 0.3f, s * 0.52f, s * 0.42f, 0, 180);
                        g.DrawLine(pen, x + s * 0.5f, y + s * 0.72f, x + s * 0.5f, y + s * 0.87f);
                        break;
                    case Glyphs.Speaker:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[]
                            {
                                new PointF(x + s * 0.14f, y + s * 0.38f), new PointF(x + s * 0.3f, y + s * 0.38f), new PointF(x + s * 0.5f, y + s * 0.2f),
                                new PointF(x + s * 0.5f, y + s * 0.8f), new PointF(x + s * 0.3f, y + s * 0.62f), new PointF(x + s * 0.14f, y + s * 0.62f)
                            });
                            g.DrawPath(pen, p);
                        }
                        g.DrawArc(pen, x + s * 0.48f, y + s * 0.32f, s * 0.2f, s * 0.36f, -60, 120);
                        g.DrawArc(pen, x + s * 0.5f, y + s * 0.2f, s * 0.36f, s * 0.6f, -60, 120);
                        break;
                    case Glyphs.Muted:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[]
                            {
                                new PointF(x + s * 0.1f, y + s * 0.38f), new PointF(x + s * 0.26f, y + s * 0.38f), new PointF(x + s * 0.46f, y + s * 0.2f),
                                new PointF(x + s * 0.46f, y + s * 0.8f), new PointF(x + s * 0.26f, y + s * 0.62f), new PointF(x + s * 0.1f, y + s * 0.62f)
                            });
                            g.DrawPath(pen, p);
                        }
                        g.DrawLine(pen, x + s * 0.62f, y + s * 0.38f, x + s * 0.86f, y + s * 0.62f);
                        g.DrawLine(pen, x + s * 0.86f, y + s * 0.38f, x + s * 0.62f, y + s * 0.62f);
                        break;
                    case Glyphs.Edit:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[] { new PointF(x + s * 0.2f, y + s * 0.8f), new PointF(x + s * 0.24f, y + s * 0.62f), new PointF(x + s * 0.64f, y + s * 0.22f), new PointF(x + s * 0.78f, y + s * 0.36f), new PointF(x + s * 0.38f, y + s * 0.76f) });
                            g.DrawPath(pen, p);
                        }
                        g.DrawLine(pen, x + s * 0.56f, y + s * 0.3f, x + s * 0.7f, y + s * 0.44f);
                        break;
                    case Glyphs.Keyboard:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.1f, y + s * 0.26f, s * 0.8f, s * 0.48f), s * 0.08f)) g.DrawPath(pen, p);
                        g.DrawLine(pen, x + s * 0.32f, y + s * 0.6f, x + s * 0.68f, y + s * 0.6f);
                        break;
                    case Glyphs.Film:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.14f, y + s * 0.2f, s * 0.72f, s * 0.6f), s * 0.1f)) g.DrawPath(pen, p);
                        {
                            PointF[] t = { new PointF(x + s * 0.43f, y + s * 0.37f), new PointF(x + s * 0.62f, y + s * 0.5f), new PointF(x + s * 0.43f, y + s * 0.63f) };
                            g.FillPolygon(br, t);
                        }
                        break;
                    case Glyphs.Clock:
                        g.DrawEllipse(pen, x + s * 0.15f, y + s * 0.15f, s * 0.7f, s * 0.7f);
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.5f, y + s * 0.3f), new PointF(x + s * 0.5f, y + s * 0.5f), new PointF(x + s * 0.64f, y + s * 0.6f) });
                        break;
                }
            }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Management;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Hindreel
{
    internal static class Install
    {
        private static string KeyName { get { return Program.Test ? "Hindreel-Test" : "Hindreel"; } }
        private static string UninstallKey { get { return @"Software\Microsoft\Windows\CurrentVersion\Uninstall\" + KeyName; } }

        public static string LocalDir
        {
            get { return Program.Test ? Path.Combine(Program.DataDir, "local") : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Hindreel"); }
        }

        public static string DefaultTarget
        {
            get
            {
                string env = Environment.GetEnvironmentVariable("HINDREEL_INSTALL");
                if (!string.IsNullOrEmpty(env)) return env;
                return Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs"), "Hindreel");
            }
        }

        private static string FlagPath { get { return Path.Combine(LocalDir, "install.json"); } }
        public static string IconPath { get { return Path.Combine(LocalDir, "Hindreel.ico"); } }

        private static string Folder(Environment.SpecialFolder f, string test)
        {
            if (!Program.Test) return Environment.GetFolderPath(f);
            string dir = Path.Combine(Program.DataDir, test);
            Directory.CreateDirectory(dir);
            return dir;
        }

        public static string DesktopPath { get { return Path.Combine(Folder(Environment.SpecialFolder.DesktopDirectory, "test-desktop"), "Hindreel.lnk"); } }
        public static string StartMenuPath { get { return Path.Combine(Folder(Environment.SpecialFolder.Programs, "test-menu"), "Hindreel.lnk"); } }

        public static string InstalledFolder
        {
            get
            {
                try
                {
                    using (RegistryKey k = Registry.CurrentUser.OpenSubKey(UninstallKey))
                    {
                        string loc = k == null ? null : k.GetValue("InstallLocation") as string;
                        if (!string.IsNullOrEmpty(loc) && Directory.Exists(loc)) return loc;
                    }
                }
                catch { }
                return null;
            }
        }

        private static bool Same(string a, string b)
        {
            if (a == null || b == null) return false;
            try { return string.Equals(Path.GetFullPath(a).TrimEnd('\\'), Path.GetFullPath(b).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase); }
            catch { return false; }
        }

        public static bool IsInstalledCopy { get { return Same(Program.AppRoot, InstalledFolder); } }

        public static bool NeedsWelcome { get { return !Program.IsExe && !IsInstalledCopy && !File.Exists(FlagPath); } }

        public static void MarkAsked()
        {
            try
            {
                Directory.CreateDirectory(LocalDir);
                File.WriteAllText(FlagPath, Json.Write(new JObj().Put("asked", true).Put("script", Program.Script ?? "").Put("time", DateTime.Now.ToString("o"))));
            }
            catch (Exception ex) { Log.Warn("Install flag: " + ex.Message); }
        }

        public static string CopyTo(string target)
        {
            if (Same(target, Program.AppRoot)) return Program.Script;
            string src = Program.AppRoot;
            Directory.CreateDirectory(Path.Combine(target, "app"));
            File.Copy(Path.Combine(src, "Hindreel.cmd"), Path.Combine(target, "Hindreel.cmd"), true);
            File.Copy(Program.Script, Path.Combine(Path.Combine(target, "app"), "Hindreel.ps1"), true);
            CopyDir(Path.Combine(src, "assets"), Path.Combine(target, "assets"), true);
            string ff = Path.Combine(Program.DataDir, "ffmpeg");
            if (Directory.Exists(ff)) CopyDir(ff, Path.Combine(Path.Combine(target, "data"), "ffmpeg"), false);
            string settings = Path.Combine(Program.DataDir, "settings.json");
            Directory.CreateDirectory(Path.Combine(target, "data"));
            string dst = Path.Combine(Path.Combine(target, "data"), "settings.json");
            if (File.Exists(settings) && !File.Exists(dst)) File.Copy(settings, dst);
            ClearWebMark(target);
            Log.Info("Installed to " + target);
            return Path.Combine(Path.Combine(target, "app"), "Hindreel.ps1");
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern bool DeleteFileW(string path);

        public static void ClearWebMark(string dir)
        {
            try
            {
                foreach (string f in Directory.GetFiles(dir, "*", SearchOption.AllDirectories)) DeleteFileW(f + ":Zone.Identifier");
            }
            catch (Exception ex) { Log.Warn("Web mark: " + ex.Message); }
        }

        private static void CopyDir(string from, string to, bool overwrite)
        {
            if (!Directory.Exists(from)) return;
            Directory.CreateDirectory(to);
            foreach (string f in Directory.GetFiles(from))
            {
                string name = Path.GetFileName(f);
                if (name.EndsWith(".tmp")) continue;
                string d = Path.Combine(to, name);
                if (overwrite || !File.Exists(d)) File.Copy(f, d, true);
            }
            foreach (string d in Directory.GetDirectories(from)) CopyDir(d, Path.Combine(to, Path.GetFileName(d)), overwrite);
        }

        public static void Register(string target, string script)
        {
            try
            {
                WriteIcon(IconPath);
                string ico = Path.Combine(Path.Combine(target, "assets"), "icon.ico");
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(UninstallKey))
                {
                    k.SetValue("DisplayName", Program.Test ? "Hindreel (test)" : "Hindreel");
                    k.SetValue("DisplayVersion", Program.Version);
                    k.SetValue("Publisher", "NovaFox");
                    k.SetValue("DisplayIcon", File.Exists(ico) ? ico : IconPath);
                    k.SetValue("InstallLocation", target);
                    k.SetValue("UninstallString", "\"" + Program.LauncherExe + "\" " + Program.ArgsFor(script) + " --uninstall");
                    k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                    k.SetValue("EstimatedSize", 100 * 1024, RegistryValueKind.DWord);
                }
                Log.Info("Registered in Apps");
            }
            catch (Exception ex) { Log.Warn("Register: " + ex.Message); }
        }

        public static void Shortcuts(bool desktop, bool startMenu, string script, string root)
        {
            if (desktop) Create(DesktopPath, script, root); else Remove(DesktopPath);
            if (startMenu) Create(StartMenuPath, script, root); else Remove(StartMenuPath);
        }

        public static void RefreshShortcuts()
        {
            if (Program.IsExe || !IsInstalledCopy) return;
            try
            {
                if (File.Exists(DesktopPath)) Create(DesktopPath, Program.Script, Program.AppRoot);
                if (File.Exists(StartMenuPath)) Create(StartMenuPath, Program.Script, Program.AppRoot);
            }
            catch (Exception ex) { Log.Warn("Shortcut refresh: " + ex.Message); }
        }

        public static void Launch(string script)
        {
            Spawn("\"" + Program.LauncherExe + "\" " + Program.ArgsFor(script) + " --wait", Path.GetDirectoryName(Path.GetDirectoryName(script)));
            Log.Info("Started installed copy: " + script);
        }

        private static void Spawn(string commandLine, string dir)
        {
            try
            {
                using (ManagementClass mc = new ManagementClass("Win32_Process"))
                {
                    object[] a = { commandLine, dir, null, null };
                    mc.InvokeMethod("Create", a);
                    return;
                }
            }
            catch (Exception ex) { Log.Warn("WMI start: " + ex.Message); }
            ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", "/c start \"\" " + commandLine);
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.WorkingDirectory = dir;
            Process.Start(psi);
        }

        public static void Uninstall()
        {
            string folder = InstalledFolder;
            try { Remove(DesktopPath); } catch (Exception ex) { Log.Warn(ex.Message); }
            try { Remove(StartMenuPath); } catch (Exception ex) { Log.Warn(ex.Message); }
            Startup.Remove();
            try { Registry.CurrentUser.DeleteSubKeyTree(UninstallKey, false); } catch (Exception ex) { Log.Warn(ex.Message); }
            Log.Info("Uninstalled" + (folder != null ? " from " + folder : ""));
            List<string> targets = new List<string>();
            if (folder != null) targets.Add(folder);
            targets.Add(LocalDir);
            StringBuilder list = new StringBuilder();
            foreach (string t in targets) list.Append(list.Length > 0 ? "," : "").Append("'").Append(t.Replace("'", "''")).Append("'");
            string cmd = "$p = " + Process.GetCurrentProcess().Id + "; try { Wait-Process -Id $p -Timeout 60 -ErrorAction SilentlyContinue } catch { }; Start-Sleep -Milliseconds 800; " +
                         "foreach ($f in @(" + list + ")) { for ($i = 0; $i -lt 20 -and (Test-Path -LiteralPath $f); $i++) { Remove-Item -LiteralPath $f -Recurse -Force -ErrorAction SilentlyContinue; Start-Sleep -Milliseconds 500 } }";
            string encoded = Convert.ToBase64String(Encoding.Unicode.GetBytes(cmd));
            Spawn("\"" + Program.LauncherExe + "\" --headless \"" + Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe") +
                  "\" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -EncodedCommand " + encoded, Path.GetTempPath());
        }

        private static void Remove(string lnk)
        {
            if (!File.Exists(lnk)) return;
            File.Delete(lnk);
            Log.Info("Shortcut removed: " + lnk);
        }

        public static bool StoreShortcut { get { return File.Exists(DesktopPath); } }

        public static void SetStoreShortcut(bool on)
        {
            try
            {
                if (!on) { Remove(DesktopPath); return; }
                string ico = Path.Combine(Program.DataDir, "Hindreel.ico");
                WriteIcon(ico);
                Link(DesktopPath, Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe"),
                    "shell:AppsFolder\\" + Program.PackageFamily + "!Hindreel", Program.DataDir, ico, 1);
                Log.Info("Shortcut created: " + DesktopPath);
            }
            catch (Exception ex) { Log.Warn("Desktop shortcut: " + ex.Message); }
        }

        private static void Create(string lnk, string script, string root)
        {
            Directory.CreateDirectory(LocalDir);
            WriteIcon(IconPath);
            Link(lnk, Program.LauncherExe, Program.ArgsFor(script), root, IconPath, 7);
            Log.Info("Shortcut created: " + lnk);
        }

        private static void Link(string lnk, string target, string args, string root, string icon, int style)
        {
            Type t = Type.GetTypeFromProgID("WScript.Shell");
            object shell = Activator.CreateInstance(t);
            try
            {
                object sc = t.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { lnk });
                Type st = sc.GetType();
                st.InvokeMember("TargetPath", BindingFlags.SetProperty, null, sc, new object[] { target });
                st.InvokeMember("Arguments", BindingFlags.SetProperty, null, sc, new object[] { args });
                st.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, sc, new object[] { root });
                st.InvokeMember("Description", BindingFlags.SetProperty, null, sc, new object[] { "Hindreel" });
                st.InvokeMember("WindowStyle", BindingFlags.SetProperty, null, sc, new object[] { style });
                st.InvokeMember("IconLocation", BindingFlags.SetProperty, null, sc, new object[] { icon + ",0" });
                st.InvokeMember("Save", BindingFlags.InvokeMethod, null, sc, null);
                Marshal.FinalReleaseComObject(sc);
            }
            finally { Marshal.FinalReleaseComObject(shell); }
        }

        public static void WriteIcon(string path)
        {
            int[] sizes = { 16, 20, 24, 32, 48, 64, 256 };
            List<byte[]> images = new List<byte[]>();
            foreach (int s in sizes)
                using (Bitmap b = Icons.App(s, Mark.Ready))
                using (MemoryStream ms = new MemoryStream())
                {
                    b.Save(ms, ImageFormat.Png);
                    images.Add(ms.ToArray());
                }
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            using (BinaryWriter w = new BinaryWriter(File.Create(path)))
            {
                w.Write((short)0);
                w.Write((short)1);
                w.Write((short)sizes.Length);
                int offset = 6 + 16 * sizes.Length;
                for (int i = 0; i < sizes.Length; i++)
                {
                    byte dim = (byte)(sizes[i] >= 256 ? 0 : sizes[i]);
                    w.Write(dim);
                    w.Write(dim);
                    w.Write((short)0);
                    w.Write((short)1);
                    w.Write((short)32);
                    w.Write(images[i].Length);
                    w.Write(offset);
                    offset += images[i].Length;
                }
                foreach (byte[] img in images) w.Write(img);
            }
        }

        public static void WriteStoreImages(string dir)
        {
            Directory.CreateDirectory(dir);
            Tile(dir, "StoreLogo.png", 50, 50, 1f);
            Tile(dir, "Square44x44Logo.png", 44, 44, 1f);
            foreach (int s in new[] { 16, 20, 24, 30, 32, 36, 40, 48, 60, 64, 72, 80, 96, 256 })
            {
                Tile(dir, "Square44x44Logo.targetsize-" + s + ".png", s, s, 1f);
                Tile(dir, "Square44x44Logo.targetsize-" + s + "_altform-unplated.png", s, s, 1f);
                Tile(dir, "Square44x44Logo.targetsize-" + s + "_altform-lightunplated.png", s, s, 1f);
            }
            Tile(dir, "SmallTile.png", 71, 71, 0.8f);
            Tile(dir, "Square150x150Logo.png", 150, 150, 0.66f);
            Tile(dir, "Wide310x150Logo.png", 310, 150, 0.66f);
            Tile(dir, "LargeTile.png", 310, 310, 0.66f);
            Tile(dir, "SplashScreen.png", 620, 300, 0.5f);
        }

        private static void Tile(string dir, string name, int w, int h, float part)
        {
            int s = (int)Math.Round(Math.Min(w, h) * part);
            using (Bitmap b = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(b))
            using (Bitmap icon = Icons.App(s, Mark.Ready))
            {
                g.Clear(Color.Transparent);
                Icons.Smooth(g);
                g.DrawImage(icon, (w - s) / 2, (h - s) / 2, s, s);
                b.Save(Path.Combine(dir, name), ImageFormat.Png);
            }
        }

        public static void WriteAssets(string dir)
        {
            Directory.CreateDirectory(dir);
            using (Bitmap b = Icons.App(256, Mark.Ready)) b.Save(Path.Combine(dir, "logo.png"), ImageFormat.Png);
            WriteIcon(Path.Combine(dir, "icon.ico"));
        }
    }

    internal sealed class WelcomeForm : DialogShell
    {
        private readonly Settings cfg;
        private readonly float sc;
        private OptionRow installRow, hereRow;
        private Label pathLabel;
        private PillButton change, go;
        private Toggle desktop, startMenu, startup;
        private string target = Install.DefaultTarget;
        private bool install = true;
        public string InstalledScript;

        public static DialogResult Ask(Settings cfg, out string installed)
        {
            using (WelcomeForm f = new WelcomeForm(cfg))
            {
                f.StartPosition = FormStartPosition.CenterScreen;
                f.ShowInTaskbar = true;
                DialogResult r = f.ShowDialog();
                installed = f.InstalledScript;
                return r;
            }
        }

        public WelcomeForm(Settings cfg)
        {
            this.cfg = cfg;
            MonitorInfo m = Monitors.AtCursor();
            sc = m == null ? 1f : m.Dpi / 96f;
            Text = "Hindreel";
            Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            BackColor = Theme.P.Bg;
            Build();
        }

        private int D(float v) { return (int)Math.Round(v * sc); }

        private void Build()
        {
            Palette p = Theme.P;
            int w = D(560), pad = D(28), cw = w - 2 * pad;
            ImageBox logo = new ImageBox(sc, Icons.App(D(60), Mark.Ready));
            logo.Location = new Point(pad, D(28));
            Controls.Add(logo);
            CloseButton close = new CloseButton(sc);
            close.Location = new Point(w - D(15) - close.Width, D(15));
            close.Click += delegate { DialogResult = DialogResult.Cancel; Close(); };
            Controls.Add(close);
            Label title = Ui.Text(L.T("wTitle"), Fonts.Head(22f * sc), p.Text, p.Bg);
            Label sub = Ui.Text(L.T("wSub"), Fonts.Body(14f * sc), p.Muted, p.Bg);
            int tx = logo.Right + D(18);
            int block = title.PreferredHeight + D(2) + sub.PreferredHeight;
            title.Location = new Point(tx, logo.Top + (logo.Height - block) / 2);
            sub.Location = new Point(tx + D(1), title.Top + title.PreferredHeight + D(2));
            Controls.Add(title);
            Controls.Add(sub);

            installRow = new OptionRow(sc, L.T("wInstall"), L.T("wInstallText"), true);
            installRow.Bounds = new Rectangle(pad, logo.Bottom + D(26), cw, D(122));
            installRow.Click += delegate { Pick(true); };
            Controls.Add(installRow);
            pathLabel = Ui.Text(target, Fonts.Body(12.5f * sc), p.Text, p.Surface);
            pathLabel.AutoSize = false;
            pathLabel.AutoEllipsis = true;
            change = new PillButton(sc, L.T("change"), false, delegate { ChangeTarget(); }, 34);
            change.Location = new Point(cw - D(16) - change.Width, D(74));
            pathLabel.Bounds = new Rectangle(D(50), change.Top + (change.Height - D(20)) / 2, change.Left - D(62), D(20));
            pathLabel.Click += delegate { Pick(true); };
            installRow.Controls.Add(pathLabel);
            installRow.Controls.Add(change);

            hereRow = new OptionRow(sc, L.T("wHere"), L.T("wHereText"), false);
            hereRow.Bounds = new Rectangle(pad, installRow.Bottom + D(10), cw, D(74));
            hereRow.Click += delegate { Pick(false); };
            Controls.Add(hereRow);

            Card card = new Card(sc);
            int row = D(54);
            card.Bounds = new Rectangle(pad, hereRow.Bottom + D(18), cw, row * 3);
            desktop = new Toggle(sc, true);
            startMenu = new Toggle(sc, true);
            startup = new Toggle(sc, cfg.StartWithWindows);
            string[] keys = { "wDesktop", "wStartMenu", "startup" };
            Toggle[] toggles = { desktop, startMenu, startup };
            for (int i = 0; i < 3; i++)
            {
                if (i > 0) card.Dividers.Add(row * i);
                Label t = Ui.Text(L.T(keys[i]), Fonts.Strong(14f * sc), p.Text, p.Surface);
                t.Location = new Point(D(20), row * i + (row - t.PreferredHeight) / 2);
                toggles[i].Location = new Point(cw - D(20) - toggles[i].Width, row * i + (row - toggles[i].Height) / 2);
                card.Controls.Add(t);
                card.Controls.Add(toggles[i]);
            }
            Controls.Add(card);

            go = new PillButton(sc, L.T("wContinue"), true, delegate { Confirm(); }, 44);
            go.Location = new Point(pad + cw - go.Width, card.Bottom + D(24));
            Controls.Add(go);
            Label version = Ui.Text(L.F("versionLabel", Program.Version), Fonts.Body(13f * sc), p.Muted, p.Bg);
            version.Location = new Point(pad + D(2), go.Top + (go.Height - version.PreferredHeight) / 2);
            Controls.Add(version);
            ClientSize = new Size(w, go.Bottom + D(26));
            ActiveControl = go;
        }

        private void Pick(bool inst)
        {
            install = inst;
            installRow.Selected = inst;
            hereRow.Selected = !inst;
            installRow.Sync();
            hereRow.Sync();
            change.Enabled = inst;
            change.Invalidate();
            pathLabel.ForeColor = inst ? Theme.P.Text : Theme.P.Faint;
            string text = L.T(inst ? "wContinue" : "wStart");
            if (go.Text != text)
            {
                int right = go.Right;
                Control parent = go.Parent;
                PillButton n = new PillButton(sc, text, true, delegate { Confirm(); }, 44);
                n.Location = new Point(right - n.Width, go.Top);
                parent.Controls.Remove(go);
                go.Dispose();
                go = n;
                parent.Controls.Add(go);
                ActiveControl = go;
            }
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Pick(true);
            Activate();
        }

        private void ChangeTarget()
        {
            using (FolderBrowserDialog d = new FolderBrowserDialog())
            {
                d.Description = L.T("pickInstall");
                d.SelectedPath = Directory.Exists(Path.GetDirectoryName(target)) ? Path.GetDirectoryName(target) : "";
                if (d.ShowDialog(this) != DialogResult.OK) return;
                target = Path.GetFileName(d.SelectedPath).Equals("Hindreel", StringComparison.OrdinalIgnoreCase) ? d.SelectedPath : Path.Combine(d.SelectedPath, "Hindreel");
                pathLabel.Text = target;
                Pick(true);
            }
        }

        private void Confirm()
        {
            try
            {
                cfg.StartWithWindows = startup.Checked;
                cfg.Save();
                if (install)
                {
                    string script = Install.CopyTo(target);
                    Install.Register(target, script);
                    Install.Shortcuts(desktop.Checked, startMenu.Checked, script, target);
                    InstalledScript = Same(script, Program.Script) ? null : script;
                }
                else Install.Shortcuts(desktop.Checked, startMenu.Checked, Program.Script, Program.AppRoot);
                Install.MarkAsked();
                DialogResult = DialogResult.OK;
                Close();
            }
            catch (Exception ex)
            {
                Log.Error("Install: " + ex);
                Dialogs.Info(this, L.T("installTitle"), L.F("wError", ex.Message));
            }
        }

        private static bool Same(string a, string b)
        {
            try { return string.Equals(Path.GetFullPath(a), Path.GetFullPath(b), StringComparison.OrdinalIgnoreCase); }
            catch { return false; }
        }

    }

    internal sealed class OptionRow : Painted
    {
        private readonly string title, text;
        public bool Selected;

        public OptionRow(float sc, string title, string text, bool selected) : base(sc)
        {
            this.title = title;
            this.text = text;
            Selected = selected;
            SetStyle(ControlStyles.Selectable, false);
            Sync();
        }

        public Color Fill { get { Palette p = Theme.P; return Selected ? p.OrangeSoft : (Hover ? p.HoverFill : p.Surface); } }

        public void Sync()
        {
            Color f = Fill;
            BackColor = f;
            foreach (Control c in Controls) if (c is Label) c.BackColor = f;
            Invalidate(true);
        }

        protected override void OnControlAdded(ControlEventArgs e)
        {
            base.OnControlAdded(e);
            e.Control.MouseEnter += delegate { Sync(); };
            e.Control.MouseLeave += delegate { Sync(); };
            if (e.Control is Label) e.Control.BackColor = Fill;
        }

        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); Sync(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); Hover = IsHandleCreated && ClientRectangle.Contains(PointToClient(Cursor.Position)); Sync(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (System.Drawing.Drawing2D.GraphicsPath path = Icons.Rounded(r, 14 * Sc))
            using (SolidBrush br = new SolidBrush(Fill))
            using (Pen pen = new Pen(Selected ? p.Orange : p.Border, Selected ? 1.6f * Sc : Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            RectangleF dot = new RectangleF(D(18), D(17), D(20), D(20));
            using (Pen pen = new Pen(Selected ? p.Orange : p.Faint, 1.8f * Sc)) g.DrawEllipse(pen, dot);
            if (Selected) using (SolidBrush br = new SolidBrush(p.Orange)) g.FillEllipse(br, RectangleF.Inflate(dot, -D(5), -D(5)));
            TextRenderer.DrawText(g, title, Fonts.Strong(15f * Sc), new Rectangle(D(50), D(14), Width - D(64), D(24)), p.Text,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter);
            TextRenderer.DrawText(g, text, Fonts.Body(13f * Sc), new Rectangle(D(50), D(40), Width - D(64), D(22)), p.Muted,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
        }
    }
}
'@,
@'
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Hindreel
{
    internal sealed class JObj : Dictionary<string, object>
    {
        public string Str(string key)
        {
            object v;
            return TryGetValue(key, out v) && v != null ? Convert.ToString(v, CultureInfo.InvariantCulture) : null;
        }

        public int Int(string key, int fallback)
        {
            object v;
            if (!TryGetValue(key, out v) || v == null) return fallback;
            if (v is double) return (int)(double)v;
            int r;
            return int.TryParse(Convert.ToString(v, CultureInfo.InvariantCulture), out r) ? r : fallback;
        }

        public bool Bool(string key, bool fallback)
        {
            object v;
            if (!TryGetValue(key, out v) || v == null) return fallback;
            return v is bool ? (bool)v : fallback;
        }

        public JObj Put(string key, object value) { this[key] = value; return this; }
    }

    internal static class Json
    {
        public static string Write(object value)
        {
            StringBuilder sb = new StringBuilder();
            Emit(sb, value);
            return sb.ToString();
        }

        private static void Emit(StringBuilder sb, object v)
        {
            if (v == null) { sb.Append("null"); return; }
            if (v is string) { Quote(sb, (string)v); return; }
            if (v is bool) { sb.Append((bool)v ? "true" : "false"); return; }
            if (v is int || v is long || v is double || v is float)
            {
                sb.Append(Convert.ToString(v, CultureInfo.InvariantCulture));
                return;
            }
            IDictionary d = v as IDictionary;
            if (d != null)
            {
                sb.Append('{');
                bool first = true;
                foreach (DictionaryEntry e in d)
                {
                    if (!first) sb.Append(',');
                    first = false;
                    Quote(sb, Convert.ToString(e.Key, CultureInfo.InvariantCulture));
                    sb.Append(':');
                    Emit(sb, e.Value);
                }
                sb.Append('}');
                return;
            }
            IEnumerable list = v as IEnumerable;
            if (list != null)
            {
                sb.Append('[');
                bool first = true;
                foreach (object o in list)
                {
                    if (!first) sb.Append(',');
                    first = false;
                    Emit(sb, o);
                }
                sb.Append(']');
                return;
            }
            Quote(sb, v.ToString());
        }

        private static void Quote(StringBuilder sb, string s)
        {
            sb.Append('"');
            foreach (char c in s)
            {
                switch (c)
                {
                    case '"': sb.Append("\\\""); break;
                    case '\\': sb.Append("\\\\"); break;
                    case '\n': sb.Append("\\n"); break;
                    case '\r': sb.Append("\\r"); break;
                    case '\t': sb.Append("\\t"); break;
                    default:
                        if (c < 32) sb.Append("\\u").Append(((int)c).ToString("x4"));
                        else sb.Append(c);
                        break;
                }
            }
            sb.Append('"');
        }

        public static JObj Parse(string text)
        {
            int i = 0;
            return Value(text, ref i) as JObj;
        }

        private static void Skip(string s, ref int i)
        {
            while (i < s.Length && char.IsWhiteSpace(s[i])) i++;
        }

        private static object Value(string s, ref int i)
        {
            Skip(s, ref i);
            if (i >= s.Length) throw new FormatException("Unexpected end");
            char c = s[i];
            if (c == '{')
            {
                JObj o = new JObj();
                i++;
                Skip(s, ref i);
                if (s[i] == '}') { i++; return o; }
                while (true)
                {
                    Skip(s, ref i);
                    string key = (string)Value(s, ref i);
                    Skip(s, ref i);
                    if (s[i] != ':') throw new FormatException("Expected :");
                    i++;
                    o[key] = Value(s, ref i);
                    Skip(s, ref i);
                    if (s[i] == ',') { i++; continue; }
                    if (s[i] == '}') { i++; return o; }
                    throw new FormatException("Expected , or }");
                }
            }
            if (c == '[')
            {
                List<object> list = new List<object>();
                i++;
                Skip(s, ref i);
                if (s[i] == ']') { i++; return list; }
                while (true)
                {
                    list.Add(Value(s, ref i));
                    Skip(s, ref i);
                    if (s[i] == ',') { i++; continue; }
                    if (s[i] == ']') { i++; return list; }
                    throw new FormatException("Expected , or ]");
                }
            }
            if (c == '"')
            {
                StringBuilder sb = new StringBuilder();
                i++;
                while (s[i] != '"')
                {
                    if (s[i] == '\\')
                    {
                        i++;
                        char e = s[i];
                        if (e == 'n') sb.Append('\n');
                        else if (e == 'r') sb.Append('\r');
                        else if (e == 't') sb.Append('\t');
                        else if (e == 'b') sb.Append('\b');
                        else if (e == 'f') sb.Append('\f');
                        else if (e == 'u') { sb.Append((char)Convert.ToInt32(s.Substring(i + 1, 4), 16)); i += 4; }
                        else sb.Append(e);
                        i++;
                    }
                    else sb.Append(s[i++]);
                }
                i++;
                return sb.ToString();
            }
            if (s.Length - i >= 4 && s.Substring(i, 4) == "true") { i += 4; return true; }
            if (s.Length - i >= 5 && s.Substring(i, 5) == "false") { i += 5; return false; }
            if (s.Length - i >= 4 && s.Substring(i, 4) == "null") { i += 4; return null; }
            int start = i;
            while (i < s.Length && "+-0123456789.eE".IndexOf(s[i]) >= 0) i++;
            if (i == start) throw new FormatException("Bad value");
            return double.Parse(s.Substring(start, i - start), CultureInfo.InvariantCulture);
        }
    }
}
'@,
@'
using System.Collections.Generic;

namespace Hindreel
{
    internal static class L
    {
        public static string Lang = "en";

        private static readonly Dictionary<string, string[]> texts = new Dictionary<string, string[]>
        {
            { "tabHome", new[] { "Home", "Accueil" } },
            { "tabShortcuts", new[] { "Shortcuts", "Raccourcis" } },
            { "tabSettings", new[] { "Settings", "Paramètres" } },
            { "tabAbout", new[] { "About", "À propos" } },

            { "stRunning", new[] { "Ready to save", "Prêt à enregistrer" } },
            { "stStarting", new[] { "Starting", "Démarrage" } },
            { "stPaused", new[] { "Paused", "En pause" } },
            { "stNoFfmpeg", new[] { "One more step", "Encore une étape" } },
            { "stFailed", new[] { "Recording stopped", "Enregistrement arrêté" } },
            { "hintRunning", new[] { "Press {0} to save {1}.", "Appuyez sur {0} pour garder {1}." } },
            { "hintRunningNoKey", new[] { "Add a shortcut to save your clips.", "Ajoutez un raccourci pour garder vos clips." } },
            { "hintStarting", new[] { "Getting the screen ready", "Préparation de l'écran" } },
            { "hintPaused", new[] { "Nothing is kept in memory.", "Rien n'est gardé en mémoire." } },
            { "hintNoFfmpeg", new[] { "Hindreel needs FFmpeg to record your screen.", "Hindreel a besoin de FFmpeg pour filmer votre écran." } },
            { "pause", new[] { "Pause", "Pause" } },
            { "resume", new[] { "Resume", "Reprendre" } },
            { "memory", new[] { "In memory: {0}, {1}", "En mémoire : {0}, {1}" } },
            { "encoderGpu", new[] { "Graphics card", "Carte graphique" } },
            { "encoderCpu", new[] { "Processor", "Processeur" } },

            { "ffTitle", new[] { "Get FFmpeg", "Obtenir FFmpeg" } },
            { "ffText", new[] { "Free, about 100 MB, downloaded once from gyan.dev.", "Gratuit, environ 100 Mo, téléchargé une fois depuis gyan.dev." } },
            { "ffDownload", new[] { "Download", "Télécharger" } },
            { "ffPick", new[] { "I have ffmpeg.exe", "J'ai ffmpeg.exe" } },
            { "ffBusy", new[] { "Downloading {0} %", "Téléchargement {0} %" } },
            { "ffError", new[] { "Download failed: {0}", "Échec du téléchargement : {0}" } },
            { "ffBlocked", new[] { "Windows blocked this ffmpeg.exe.", "Windows a bloqué ce ffmpeg.exe." } },

            { "recent", new[] { "Recent clips", "Clips récents" } },
            { "openFolder", new[] { "Open folder", "Ouvrir le dossier" } },
            { "noClips", new[] { "Your clips will appear here.", "Vos clips apparaîtront ici." } },
            { "noClipsHint", new[] { "Press {0} after something great happens.", "Appuyez sur {0} après un bon moment." } },
            { "play", new[] { "Play", "Lire" } },
            { "showInFolder", new[] { "Show in folder", "Afficher dans le dossier" } },
            { "delete", new[] { "Delete", "Supprimer" } },
            { "confirmDeleteClip", new[] { "Send {0} to the Recycle Bin?", "Envoyer {0} à la corbeille ?" } },

            { "shortcuts", new[] { "Shortcuts", "Raccourcis" } },
            { "add", new[] { "Add", "Ajouter" } },
            { "saveLastN", new[] { "Save {0}", "Garder {0}" } },
            { "noKey", new[] { "No key yet", "Pas encore de touche" } },
            { "keyTaken", new[] { "Used by another app", "Utilisé par une autre appli" } },
            { "keepHint", new[] { "Hindreel keeps {0} in memory, the length of your longest shortcut.", "Hindreel garde {0} en mémoire, la durée de votre plus long raccourci." } },
            { "noShortcuts", new[] { "No shortcut yet", "Aucun raccourci" } },
            { "editTitle", new[] { "Shortcut", "Raccourci" } },
            { "newTitle", new[] { "New shortcut", "Nouveau raccourci" } },
            { "length", new[] { "Clip length", "Durée du clip" } },
            { "seconds", new[] { "Seconds", "Secondes" } },
            { "keys", new[] { "Keys", "Touches" } },
            { "keysHint", new[] { "Click, then press the keys.", "Cliquez, puis appuyez sur les touches." } },
            { "save", new[] { "Save", "Enregistrer" } },
            { "cancel", new[] { "Cancel", "Annuler" } },
            { "recording", new[] { "Press keys...", "Appuyez..." } },
            { "addModifier", new[] { "Add Ctrl, Alt or Shift", "Ajoutez Ctrl, Alt ou Maj" } },
            { "none", new[] { "None", "Aucun" } },
            { "keyShift", new[] { "Shift", "Maj" } },
            { "keySpace", new[] { "Space", "Espace" } },
            { "duplicateKey", new[] { "Another shortcut already uses these keys.", "Un autre raccourci utilise déjà ces touches." } },
            { "lengthRange", new[] { "Between 1 and 600 seconds.", "Entre 1 et 600 secondes." } },

            { "secVideo", new[] { "Video", "Vidéo" } },
            { "secAudio", new[] { "Audio", "Audio" } },
            { "secClips", new[] { "Clips", "Clips" } },
            { "secGeneral", new[] { "General", "Général" } },
            { "screen", new[] { "Screen", "Écran" } },
            { "screenN", new[] { "Screen {0}", "Écran {0}" } },
            { "screenMain", new[] { "(main)", "(principal)" } },
            { "fps", new[] { "Frame rate", "Images par seconde" } },
            { "quality", new[] { "Quality", "Qualité" } },
            { "qLow", new[] { "Low", "Basse" } },
            { "qMedium", new[] { "Medium", "Moyenne" } },
            { "qHigh", new[] { "High", "Haute" } },
            { "qMax", new[] { "Max", "Max" } },
            { "resolution", new[] { "Resolution", "Résolution" } },
            { "resNative", new[] { "Native", "Native" } },
            { "resHint", new[] { "Lower resolutions use a bit more processor.", "Les résolutions réduites utilisent un peu plus de processeur." } },
            { "encoder", new[] { "Encoder", "Encodeur" } },
            { "encAuto", new[] { "Auto", "Auto" } },
            { "encHint", new[] { "Now: {0}", "Actuel : {0}" } },
            { "cursor", new[] { "Mouse pointer", "Pointeur de la souris" } },
            { "memoryUse", new[] { "About {0} of memory for {1}.", "Environ {0} de mémoire pour {1}." } },
            { "systemAudio", new[] { "PC sound", "Son du PC" } },
            { "systemAudioHint", new[] { "Games, videos, calls", "Jeux, vidéos, appels" } },
            { "mic", new[] { "Microphone", "Microphone" } },
            { "micHint", new[] { "Your voice", "Votre voix" } },
            { "device", new[] { "Device", "Appareil" } },
            { "defaultDevice", new[] { "Windows default", "Par défaut de Windows" } },
            { "systemVolume", new[] { "PC sound volume", "Volume du son du PC" } },
            { "micVolume", new[] { "Microphone volume", "Volume du microphone" } },
            { "separate", new[] { "Separate tracks", "Pistes séparées" } },
            { "separateHint", new[] { "PC sound and voice on their own tracks, for editing", "Son du PC et voix sur leur propre piste, pour le montage" } },
            { "appSounds", new[] { "App sounds", "Sons des applis" } },
            { "appSoundsAll", new[] { "Every app at its normal volume", "Toutes les applis à leur volume normal" } },
            { "appIsMuted", new[] { "{0} muted", "{0} coupé" } },
            { "appSoundsNeeds", new[] { "Needs Windows 11", "Nécessite Windows 11" } },
            { "appSoundsText", new[] { "Set how loud each app is in your clips, or mute one, like your music. Hindreel remembers it for the next time the app opens.", "Réglez le volume de chaque appli dans vos clips, ou coupez-en une, comme votre musique. Hindreel s'en souvient la prochaine fois que l'appli s'ouvre." } },
            { "appSoundsEmpty", new[] { "No app has made a sound yet. Open the app and play something, then come back here.", "Aucune appli n'a encore fait de son. Ouvrez l'appli et lancez un son, puis revenez ici." } },
            { "playingNow", new[] { "Playing sound now", "Joue du son en ce moment" } },
            { "mutedLabel", new[] { "Muted", "Son coupé" } },
            { "mute", new[] { "Mute", "Couper le son" } },
            { "unmute", new[] { "Unmute", "Remettre le son" } },
            { "adjust", new[] { "Adjust", "Régler" } },
            { "capture", new[] { "Capture", "Capturer" } },
            { "recordingName", new[] { "Recording", "Enregistrement" } },
            { "stRecording", new[] { "Recording {0}", "Enregistrement {0}" } },
            { "stRecPaused", new[] { "Recording paused {0}", "En pause, {0}" } },
            { "hintRecKeys", new[] { "{0} to stop and save, {1} to pause.", "{0} pour arrêter, {1} pour la pause." } },
            { "hintRecPausedKeys", new[] { "{1} to resume, {0} to stop and save.", "{1} pour reprendre, {0} pour arrêter." } },
            { "hintRecStopKey", new[] { "{0} to stop and save.", "{0} pour arrêter et enregistrer." } },
            { "hintRec", new[] { "Stop to save the video in your clip folder.", "Arrêtez pour enregistrer la vidéo dans votre dossier." } },
            { "hintRecPaused", new[] { "Resume when you are ready.", "Reprenez quand vous êtes prêt." } },
            { "recMeta", new[] { "{0} so far, {1}", "{0} pour l'instant, {1}" } },
            { "freeOn", new[] { "{0} free on\u00A0{1}", "{0} libres sur\u00A0{1}" } },
            { "record", new[] { "Record", "Filmer" } },
            { "stop", new[] { "Stop", "Arrêter" } },
            { "startRecording", new[] { "Start recording", "Démarrer l'enregistrement" } },
            { "stopRecording", new[] { "Stop and save the recording", "Arrêter et enregistrer" } },
            { "pauseRecording", new[] { "Pause the recording", "Mettre l'enregistrement en pause" } },
            { "resumeRecording", new[] { "Resume the recording", "Reprendre l'enregistrement" } },
            { "osdRecStarted", new[] { "Recording", "Enregistrement" } },
            { "osdRecPaused", new[] { "Recording paused", "Enregistrement en pause" } },
            { "osdRecResumed", new[] { "Recording resumed", "Enregistrement repris" } },
            { "osdRecSaved", new[] { "Recording saved, {0}", "Enregistrement sauvegardé, {0}" } },
            { "osdRecFailed", new[] { "Recording could not start", "L'enregistrement n'a pas pu démarrer" } },
            { "osdRecStopped", new[] { "Recording stopped", "Enregistrement arrêté" } },
            { "osdRecSpace", new[] { "Recording stopped, {0} is almost full", "Enregistrement arrêté, {0} est presque plein" } },
            { "osdLowSpace", new[] { "Low space on {0}: {1} left", "Peu d'espace sur {0} : il reste {1}" } },
            { "osdRecovered", new[] { "An unfinished recording was saved", "Un enregistrement inachevé a été sauvegardé" } },
            { "errSpace", new[] { "Not enough space on\u00A0{0} ({1} free)", "Pas assez d'espace sur\u00A0{0} ({1} libres)" } },
            { "errJoinKept", new[] { "The video could not be joined, its pieces are in your clip folder", "La vidéo n'a pas pu être assemblée, ses morceaux sont dans votre dossier" } },
            { "action", new[] { "Action", "Action" } },
            { "actClip", new[] { "Save a clip", "Sauver un clip" } },
            { "actRecord", new[] { "Start or stop", "Démarrer ou arrêter" } },
            { "actPause", new[] { "Pause", "Pause" } },
            { "kindRecord", new[] { "Start or stop recording", "Démarrer ou arrêter l'enregistrement" } },
            { "kindPause", new[] { "Pause or resume recording", "Mettre en pause ou reprendre" } },
            { "badgeRec", new[] { "REC", "REC" } },            { "captureScreen", new[] { "Screen", "Écran" } },
            { "countdown", new[] { "Countdown before recording", "Compte à rebours" } },
            { "countdownHint", new[] { "3 seconds before a recording starts or resumes", "3 secondes avant qu'un enregistrement démarre ou reprenne" } },
            { "osdRecIn", new[] { "Recording in {0}", "Enregistrement dans {0}" } },
            { "osdResumeIn", new[] { "Resuming in {0}", "Reprise dans {0}" } },
            { "osdCancelled", new[] { "Recording cancelled", "Enregistrement annulé" } },            { "captureWindow", new[] { "Window", "Fenêtre" } },
            { "osdNotReady", new[] { "The screen is not ready yet", "L'écran n'est pas encore prêt" } },
            { "window", new[] { "Window", "Fenêtre" } },
            { "windowClosed", new[] { "{0} (closed)", "{0} (fermée)" } },
            { "windowClosedHint", new[] { "Closed, the screen is recorded until it opens", "Fermée, l'écran est enregistré en attendant" } },
            { "windowNone", new[] { "Choose a window to record", "Choisissez une fenêtre à enregistrer" } },
            { "noWindows", new[] { "No window open", "Aucune fenêtre ouverte" } },
            { "windowWaiting", new[] { "{0} is closed, recording the screen", "{0} est fermée, enregistrement de l'écran" } },
            { "choose", new[] { "Choose", "Choisir" } },
            { "done", new[] { "Done", "Terminé" } },
            { "folder", new[] { "Folder", "Dossier" } },
            { "change", new[] { "Change", "Changer" } },
            { "pickFolder", new[] { "Where should clips be saved?", "Où enregistrer les clips ?" } },
            { "format", new[] { "Format", "Format" } },
            { "formatHint", new[] { "MP4 plays everywhere, MKV survives crashes better", "MP4 se lit partout, MKV résiste mieux aux plantages" } },
            { "nameAfterApp", new[] { "Name clips after the app", "Nommer les clips d'après l'appli" } },
            { "nameAfterAppHint", new[] { "Like \"Firefox 2026-12-19 14-03-22\"", "Par exemple \"Firefox 2026-12-19 14-03-22\"" } },
            { "sound", new[] { "Sound when saved", "Son à l'enregistrement" } },
            { "message", new[] { "Message when saved", "Message à l'enregistrement" } },
            { "language", new[] { "Language", "Langue" } },
            { "theme", new[] { "Theme", "Thème" } },
            { "themeLight", new[] { "Light", "Clair" } },
            { "themeSystem", new[] { "System", "Système" } },
            { "themeDark", new[] { "Dark", "Sombre" } },
            { "startup", new[] { "Start with Windows", "Démarrer avec Windows" } },
            { "startupHint", new[] { "Ready to save from the moment you sign in", "Prêt dès que vous ouvrez votre session" } },
            { "ffmpeg", new[] { "FFmpeg", "FFmpeg" } },
            { "ffMissing", new[] { "Not found", "Introuvable" } },
            { "logs", new[] { "Logs", "Logs" } },
            { "open", new[] { "Open", "Ouvrir" } },
            { "installTitle", new[] { "Install on this PC", "Installer sur ce PC" } },
            { "installHint", new[] { "Runs from this folder for now", "Lancé depuis ce dossier pour l'instant" } },
            { "install", new[] { "Install", "Installer" } },
            { "uninstallTitle", new[] { "Uninstall Hindreel", "Désinstaller Hindreel" } },
            { "uninstallHint", new[] { "Your clips are kept", "Vos clips sont conservés" } },
            { "uninstall", new[] { "Uninstall", "Désinstaller" } },
            { "uninstallAsk", new[] { "Remove Hindreel from this PC? Your clips in {0} are kept.", "Retirer Hindreel de ce PC ? Vos clips dans {0} sont conservés." } },
            { "uninstallDone", new[] { "Hindreel was removed. Your clips are still in {0}.", "Hindreel a été retiré. Vos clips sont toujours dans {0}." } },

            { "about", new[] { "Saves what just happened on your screen. Press a shortcut and the last seconds become a clip.", "Garde ce qui vient de se passer à l'écran. Un raccourci, et les dernières secondes deviennent un clip." } },
            { "versionLabel", new[] { "Version {0}", "Version {0}" } },
            { "novaSub", new[] { "More apps and games on novafox.fr", "Plus d'applis et de jeux sur novafox.fr" } },
            { "ffCredit", new[] { "Records with FFmpeg, free software under the GPL.", "Enregistre avec FFmpeg, logiciel libre sous licence GPL." } },

            { "menuOpen", new[] { "Open Hindreel", "Ouvrir Hindreel" } },
            { "menuSave", new[] { "Save {0}", "Garder {0}" } },
            { "menuFolder", new[] { "Open clips folder", "Ouvrir le dossier des clips" } },
            { "menuQuit", new[] { "Quit", "Quitter" } },

            { "osdSaved", new[] { "Clip saved, {0}", "Clip enregistré, {0}" } },
            { "osdFailed", new[] { "Clip not saved", "Clip non enregistré" } },
            { "errNothing", new[] { "Nothing recorded yet.", "Rien n'a encore été filmé." } },
            { "errSave", new[] { "The clip could not be written. See the logs.", "Le clip n'a pas pu être écrit. Voir les logs." } },
            { "errCapture", new[] { "The screen could not be captured. Retrying soon.", "L'écran n'a pas pu être capturé. Nouvel essai bientôt." } },
            { "errDuplicate", new[] { "Windows refused to share this screen. Retrying soon.", "Windows a refusé de partager cet écran. Nouvel essai bientôt." } },
            { "errBlocked", new[] { "Windows blocked FFmpeg. Choose another ffmpeg.exe in Settings.", "Windows a bloqué FFmpeg. Choisissez un autre ffmpeg.exe dans les paramètres." } },
            { "errNoScreen", new[] { "No screen found.", "Aucun écran trouvé." } },
            { "errNotRunning", new[] { "Hindreel is not recording right now.", "Hindreel ne filme pas en ce moment." } },

            { "wTitle", new[] { "Welcome to Hindreel", "Bienvenue dans Hindreel" } },
            { "wSub", new[] { "Your last seconds, one shortcut away.", "Vos dernières secondes, à un raccourci." } },
            { "wInstall", new[] { "Install on this PC", "Installer sur ce PC" } },
            { "wInstallText", new[] { "Recommended. Adds Hindreel to the Start menu and to Apps.", "Recommandé. Ajoute Hindreel au menu Démarrer et aux Applications." } },
            { "wHere", new[] { "Run from this folder", "Lancer depuis ce dossier" } },
            { "wHereText", new[] { "Nothing is copied. You can install later in Settings.", "Rien n'est copié. Vous pourrez installer plus tard dans les paramètres." } },
            { "wDesktop", new[] { "Shortcut on the desktop", "Raccourci sur le bureau" } },
            { "wStartMenu", new[] { "Shortcut in the Start menu", "Raccourci dans le menu Démarrer" } },
            { "wContinue", new[] { "Install and start", "Installer et démarrer" } },
            { "wStart", new[] { "Start Hindreel", "Démarrer Hindreel" } },
            { "wError", new[] { "Hindreel could not be installed: {0}", "Hindreel n'a pas pu être installé : {0}" } },
            { "pickInstall", new[] { "Where should Hindreel be installed?", "Où installer Hindreel ?" } },
            { "loading", new[] { "Loading...", "Chargement..." } },
        };

        public static string T(string key)
        {
            string[] v;
            if (!texts.TryGetValue(key, out v)) return key;
            return Lang == "fr" ? v[1] : v[0];
        }

        public static string F(string key, params object[] args)
        {
            return string.Format(T(key), args);
        }

        public static string Duration(double seconds)
        {
            int s = (int)System.Math.Round(seconds);
            if (s < 60) return s + " s";
            if (s % 60 == 0) return (s / 60) + " min";
            return (s / 60) + " min " + (s % 60).ToString("00");
        }

        public static string Size(long bytes)
        {
            if (bytes < 1024 * 1024) return (bytes / 1024) + (Lang == "fr" ? "\u00A0Ko" : "\u00A0KB");
            double mb = bytes / (1024.0 * 1024.0);
            System.Globalization.CultureInfo ci = System.Globalization.CultureInfo.GetCultureInfo(Lang == "fr" ? "fr-FR" : "en-US");
            if (mb < 1024) return mb.ToString(mb < 10 ? "0.0" : "0", ci) + (Lang == "fr" ? "\u00A0Mo" : "\u00A0MB");
            return (mb / 1024).ToString("0.0", ci) + (Lang == "fr" ? "\u00A0Go" : "\u00A0GB");
        }

        public static string Last(double seconds)
        {
            int s = (int)System.Math.Round(seconds);
            bool fr = Lang == "fr";
            if (s < 60) return fr ? "les " + s + " dernières secondes" : "the last " + s + " seconds";
            if (s == 60) return fr ? "la dernière minute" : "the last minute";
            if (s % 60 == 0) return fr ? "les " + (s / 60) + " dernières minutes" : "the last " + (s / 60) + " minutes";
            return fr ? "les dernières " + Duration(s) : "the last " + Duration(s);
        }

        public static string Cap(string s)
        {
            return string.IsNullOrEmpty(s) ? s : char.ToUpper(s[0]) + s.Substring(1);
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class MainForm : Form
    {
        public const int PageHome = 0, PageShortcuts = 1, PageSettings = 2, PageAbout = 3, PageEdit = 4;
        private const int W = 640, H = 700, HeaderH = 64;
        private readonly TrayApp app;
        private float sc;
        private int page;
        public int SettingsSection;
        private Pane header, content;
        private Bitmap logo;
        private Label statusTitle, statusHint, statusMeta, ffLabel;
        private StatusDot dot;
        private ProgressLine ffBar;
        private string signature = "";
        private readonly System.Windows.Forms.Timer tick = new System.Windows.Forms.Timer();
        private int editIndex = -1;
        private Shortcut editing;
        private TextField editSeconds;
        private KeyBox editKeys;
        private Label editError;
        private Segmented editPresets;
        private List<AudioDevice> renderDevices, captureDevices;
        private List<ScreenInfo> screens;
        private readonly HashSet<string> thumbsQueued = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        private static readonly int[] Presets = { 5, 15, 30, 60, 120, 300 };

        public MainForm(TrayApp app, int page)
        {
            this.app = app;
            this.page = page;
            MonitorInfo m = Monitors.AtCursor();
            sc = m == null ? 1f : m.Dpi / 96f;
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            DoubleBuffered = true;
            KeyPreview = true;
            ShowInTaskbar = true;
            Text = "Hindreel";
            Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            Size = new Size(D(W), D(H));
            if (m != null) Location = new Point(m.Work.Left + (m.Work.Width - Width) / 2, m.Work.Top + (m.Work.Height - Height) / 2);
            Build();
            tick.Interval = 1000;
            tick.Tick += delegate { Tick(); };
            tick.Start();
            app.ClipsChanged += OnClips;
        }

        private int D(float v) { return (int)Math.Round(v * sc); }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ClassStyle |= 0x20000;
                cp.Style |= 0x20000 | 0x80000;
                return cp;
            }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            Frame.Apply(Handle);
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == Native.WM_DPICHANGED)
            {
                sc = (m.WParam.ToInt32() & 0xFFFF) / 96f;
                RECT r = (RECT)Marshal.PtrToStructure(m.LParam, typeof(RECT));
                Bounds = new Rectangle(r.Left, r.Top, D(W), D(H));
                Build();
                m.Result = IntPtr.Zero;
                return;
            }
            base.WndProc(ref m);
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.Escape && !(ActiveControl is KeyBox))
            {
                if (page == PageEdit) Go(PageShortcuts); else Close();
                return true;
            }
            return base.ProcessCmdKey(ref msg, keyData);
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            tick.Stop();
            tick.Dispose();
            app.ClipsChanged -= OnClips;
            app.SuspendHotkeys(false);
            base.OnFormClosed(e);
        }

        private void OnClips()
        {
            if (page == PageHome) Rebuild();
        }

        public void Rebuild()
        {
            if (IsDisposed) return;
            if (IsHandleCreated) BeginInvoke((Action)Build); else Build();
        }

        private void Go(int p)
        {
            if (p == page) return;
            if (page == PageEdit) app.SuspendHotkeys(false);
            page = p;
            Rebuild();
        }

        public void RefreshState()
        {
            if (IsDisposed) return;
            if (page == PageHome && Signature() != signature) { Build(); return; }
            Tick();
        }

        private void Tick()
        {
            if (page != PageHome || statusTitle == null) return;
            statusTitle.Text = app.StatusTitle();
            statusHint.Text = app.StatusHint();
            if (statusMeta != null) statusMeta.Text = Meta();
            if (dot != null) dot.Mark = app.CurrentMark;
            if (ffBar != null) ffBar.Value = app.DownloadProgress;
            if (ffLabel != null && app.DownloadBusy) ffLabel.Text = L.F("ffBusy", (int)(app.DownloadProgress * 100));
        }

        private string Meta()
        {
            if (app.Recording) return L.F("recMeta", L.Size(app.RecBytes), app.SpaceText());
            if (app.State != RecState.Running) return "";
            if (app.Preview) return L.F("memory", L.Duration(app.Cfg.BufferSeconds), L.Size(Estimate(app.Cfg, null)));
            if (app.Cfg.WindowMode && app.Rec.WindowMissing) return app.Cfg.WindowExe == "" ? L.T("windowNone") : L.F("windowWaiting", app.Cfg.WindowName);
            double secs = Math.Min(app.Rec.BufferedSeconds, app.Cfg.BufferSeconds);
            return L.F("memory", L.Duration(secs), L.Size(app.Rec.MemoryBytes));
        }

        private string Signature()
        {
            StringBuilder sb = new StringBuilder();
            sb.Append(app.State).Append(app.DownloadBusy).Append(app.DownloadError).Append(app.Cfg.Paused).Append(L.Lang).Append(app.Recording).Append(app.RecPaused).Append(app.Saving).Append(app.CountingDown);
            return sb.ToString();
        }

        private void Build()
        {
            if (IsDisposed) return;
            SuspendLayout();
            Control[] old = new Control[Controls.Count];
            Controls.CopyTo(old, 0);
            Controls.Clear();
            foreach (Control c in old) c.Dispose();
            statusTitle = statusHint = statusMeta = ffLabel = null;
            dot = null;
            ffBar = null;

            Palette p = Theme.P;
            BackColor = p.Bg;
            if (logo != null) logo.Dispose();
            logo = Icons.App(D(30), app.CurrentMark == Mark.Off ? Mark.Off : Mark.Ready);

            header = new Pane();
            header.Bounds = new Rectangle(0, 0, ClientSize.Width, D(HeaderH));
            header.BackColor = p.Bg;
            header.Paint += PaintHeader;
            header.MouseDown += Drag;
            Font hf = Fonts.Head(18f * sc);
            int x = D(60) + TextRenderer.MeasureText("Hindreel", hf, Size.Empty, TextFormatFlags.NoPadding).Width + D(14);
            string[] names = { L.T("tabHome"), L.T("tabShortcuts"), L.T("tabSettings"), L.T("tabAbout") };
            for (int i = 0; i < names.Length; i++)
            {
                int index = i;
                TabPill t = new TabPill(sc, names[i], i == page || (i == PageShortcuts && page == PageEdit));
                t.Location = new Point(x, (header.Height - t.Height) / 2);
                t.Click += delegate { Go(index); };
                header.Controls.Add(t);
                x = t.Right + D(2);
            }
            CloseButton close = new CloseButton(sc);
            close.Location = new Point(header.Width - D(15) - close.Width, (header.Height - close.Height) / 2);
            close.Click += delegate { Close(); };
            header.Controls.Add(close);

            content = new Pane();
            content.Bounds = new Rectangle(0, header.Bottom, ClientSize.Width, ClientSize.Height - header.Bottom);
            content.BackColor = p.Bg;
            content.MouseDown += Drag;

            if (page == PageHome) BuildHome();
            else if (page == PageShortcuts) BuildShortcuts();
            else if (page == PageSettings) BuildSettings();
            else if (page == PageAbout) BuildAbout();
            else BuildEdit();

            Controls.Add(content);
            Controls.Add(header);
            ResumeLayout();
            if (IsHandleCreated) Frame.Apply(Handle);
            signature = Signature();
            Tick();
            if (page != PageEdit) ActiveControl = null;
        }

        private void PaintHeader(object sender, PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            Icons.Smooth(g);
            g.DrawImage(logo, D(20), (header.Height - logo.Height) / 2);
            TextRenderer.DrawText(g, "Hindreel", Fonts.Head(18f * sc), new Rectangle(D(60), 0, D(200), header.Height), p.Text,
                TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(sc))))
                g.DrawLine(pen, 0, header.Height - 1, header.Width, header.Height - 1);
        }

        private void Drag(object sender, MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            Native.ReleaseCapture();
            Native.SendMessage(Handle, Native.WM_NCLBUTTONDOWN, new IntPtr(Native.HTCAPTION), IntPtr.Zero);
        }

        private int Pad { get { return D(24); } }
        private int Cw { get { return content.Width - 2 * Pad; } }

        private void Row(Control card, int top, int height, string title, string hint, Control control, Color hintColor)
        {
            Palette p = Theme.P;
            int right = card.Width - D(20);
            if (control != null)
            {
                control.Location = new Point(right - control.Width, top + (height - control.Height) / 2);
                card.Controls.Add(control);
                right = control.Left - D(16);
            }
            Label t = Ui.Text(title, Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            t.MaximumSize = new Size(right - D(20), 0);
            card.Controls.Add(t);
            if (hint == null)
            {
                t.Location = new Point(D(20), top + (height - t.PreferredHeight) / 2);
                return;
            }
            Label h = Ui.Text(hint, Fonts.Body(13f * sc), hintColor.IsEmpty ? p.Muted : hintColor, p.Surface);
            h.MaximumSize = new Size(right - D(20), 0);
            h.AutoEllipsis = true;
            int block = t.PreferredHeight + D(3) + h.PreferredHeight;
            t.Location = new Point(D(20), top + (height - block) / 2);
            h.Location = new Point(D(20), t.Top + t.PreferredHeight + D(3));
            card.Controls.Add(h);
        }

        private Card Rows(int top, int[] heights)
        {
            Card card = new Card(sc);
            int total = 0;
            for (int i = 0; i < heights.Length; i++)
            {
                if (i > 0) card.Dividers.Add(total);
                total += heights[i];
            }
            card.Bounds = new Rectangle(Pad, top, Cw, total);
            content.Controls.Add(card);
            return card;
        }

        private static int Offset(int[] heights, int i)
        {
            int y = 0;
            for (int k = 0; k < i; k++) y += heights[k];
            return y;
        }

        private void BuildHome()
        {
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            RecState st = app.State;

            Card status = new Card(sc);
            status.Bounds = new Rectangle(pad, pad, cw, D(120));
            dot = new StatusDot(sc, 64, app.CurrentMark);
            dot.Location = new Point(D(22), (status.Height - dot.Height) / 2);
            status.Controls.Add(dot);
            List<PillButton> acts = new List<PillButton>();
            bool recording = app.Recording;
            if (recording)
            {
                acts.Add(new PillButton(sc, L.T(app.RecPaused ? "resume" : "pause"), false, delegate { app.ToggleRecordingPause(); }, 36));
                acts.Add(new PillButton(sc, L.T("stop"), true, delegate { app.StopRecording(null); }, 36));
            }
            else if (st == RecState.Running || st == RecState.Paused || st == RecState.Starting || st == RecState.Failed)
            {
                if (st == RecState.Running || st == RecState.Paused || app.CountingDown) acts.Add(new PillButton(sc, L.T(app.CountingDown ? "cancel" : "record"), false, delegate { app.ToggleRecording(); }, 36));
                acts.Add(new PillButton(sc, L.T(app.Cfg.Paused ? "resume" : "pause"), app.Cfg.Paused, delegate { app.TogglePause(); }, 36));
            }
            int ax = cw - D(22);
            for (int i = acts.Count - 1; i >= 0; i--)
            {
                ax -= acts[i].Width;
                acts[i].Left = ax;
                ax -= D(8);
                status.Controls.Add(acts[i]);
            }
            int textRight = (acts.Count > 0 ? acts[0].Left : cw) - D(18);
            int tx = dot.Right + D(18);
            statusTitle = Ui.Text(app.StatusTitle(), Fonts.Head(19f * sc), p.Text, p.Surface);
            statusHint = Ui.Text(app.StatusHint(), Fonts.Body(13.5f * sc), p.Text, p.Surface);
            statusMeta = Ui.Text(Meta(), Fonts.Body(12.5f * sc), p.Muted, p.Surface);
            statusTitle.MaximumSize = statusHint.MaximumSize = statusMeta.MaximumSize = new Size(textRight - tx, 0);
            int tw = textRight - tx;
            foreach (Label l in new[] { statusTitle, statusHint, statusMeta })
            {
                l.AutoSize = false;
                l.Size = new Size(tw, TextRenderer.MeasureText(l.Text.Length > 0 ? l.Text : " ", l.Font, new Size(tw, 0), TextFormatFlags.WordBreak).Height + D(2));
            }
            bool showMeta = statusMeta.Text.Length > 0;
            int block = statusTitle.Height + D(4) + statusHint.Height + (showMeta ? D(4) + statusMeta.Height : 0);
            status.Height = Math.Max(D(120), block + D(40));
            dot.Top = (status.Height - dot.Height) / 2;
            foreach (PillButton a in acts) a.Top = (status.Height - a.Height) / 2;
            statusTitle.Location = new Point(tx - D(1), (status.Height - block) / 2);
            statusHint.Location = new Point(tx, statusTitle.Bottom + D(4));
            statusMeta.Location = new Point(tx, statusHint.Bottom + D(4));
            status.Controls.Add(statusTitle);
            status.Controls.Add(statusHint);
            if (showMeta) status.Controls.Add(statusMeta);
            content.Controls.Add(status);

            int top = status.Bottom + D(16);
            if (st == RecState.NoFfmpeg)
            {
                Card ff = new Card(sc);
                ff.Bounds = new Rectangle(pad, top, cw, D(156));
                Label t = Ui.Text(L.T("ffTitle"), Fonts.Head(16.5f * sc), p.Text, p.Surface);
                t.Location = new Point(D(20), D(18));
                ff.Controls.Add(t);
                ffLabel = Ui.Text(app.DownloadError != null ? L.F("ffError", app.DownloadError) : app.DownloadBusy ? L.F("ffBusy", (int)(app.DownloadProgress * 100)) : L.T("ffText"),
                    Fonts.Body(13.5f * sc), app.DownloadError != null ? p.Danger : p.Muted, p.Surface);
                ffLabel.MaximumSize = new Size(cw - D(40), 0);
                ffLabel.Location = new Point(D(20), t.Bottom + D(6));
                ff.Controls.Add(ffLabel);
                if (app.DownloadBusy)
                {
                    ffBar = new ProgressLine(sc, cw - D(40));
                    ffBar.Location = new Point(D(20), D(112));
                    ffBar.Value = app.DownloadProgress;
                    ff.Controls.Add(ffBar);
                }
                else
                {
                    PillButton dl = new PillButton(sc, L.T("ffDownload"), true, delegate { app.StartDownload(); }, 44);
                    dl.Location = new Point(D(20), ff.Height - D(20) - dl.Height);
                    ff.Controls.Add(dl);
                    PillButton pick = new PillButton(sc, L.T("ffPick"), false, delegate { app.PickFfmpeg(this); }, 44);
                    pick.Location = new Point(dl.Right + D(10), dl.Top);
                    ff.Controls.Add(pick);
                }
                content.Controls.Add(ff);
                top = ff.Bottom + D(16);
            }

            Label head = Ui.Text(L.T("recent"), Fonts.Head(16f * sc), p.Text, p.Bg);
            PillButton open = new PillButton(sc, L.T("openFolder"), false, delegate { app.OpenFolder(); }, 34);
            open.Location = new Point(pad + cw - open.Width, top);
            head.Location = new Point(pad + D(2), top + (open.Height - head.PreferredHeight) / 2);
            content.Controls.Add(head);
            content.Controls.Add(open);

            Card list = new Card(sc);
            list.Bounds = new Rectangle(pad, open.Bottom + D(12), cw, content.Height - open.Bottom - D(12) - pad);
            content.Controls.Add(list);
            List<ClipFile> clips = app.Clips(30);
            if (clips.Count == 0)
            {
                StatusDot g = new StatusDot(sc, 52, Mark.Off);
                g.Location = new Point((list.Width - g.Width) / 2, list.Height / 2 - D(62));
                list.Controls.Add(g);
                Label e1 = Ui.Centered(L.T("noClips"), Fonts.Strong(15f * sc), p.Text, p.Surface, list.Width - D(8), g.Bottom + D(14));
                e1.Left = D(4);
                list.Controls.Add(e1);
                Shortcut s = FirstShortcut();
                if (s != null)
                {
                    Label e2 = Ui.Centered(L.F("noClipsHint", s.Keys.Display()), Fonts.Body(13.5f * sc), p.Muted, p.Surface, list.Width - D(8), e1.Bottom + D(4));
                    e2.Left = D(4);
                    list.Controls.Add(e2);
                }
                return;
            }
            Pane host = new Pane();
            host.BackColor = p.Surface;
            host.Bounds = new Rectangle(D(5), D(5), list.Width - D(10), list.Height - D(10));
            host.AutoScroll = true;
            list.Controls.Add(host);
            int rowH = D(76), y = 0;
            int inner = clips.Count * rowH > host.Height ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
            List<string> missing = new List<string>();
            for (int i = 0; i < clips.Count; i++)
            {
                if (!File.Exists(Thumbs.For(clips[i].Path)) && i < 8) missing.Add(clips[i].Path);
                AddClipRow(host, clips[i], y, inner, rowH, i > 0);
                y += rowH;
            }
            MakeThumbs(missing);
        }

        private Shortcut FirstShortcut()
        {
            Shortcut best = null;
            foreach (Shortcut s in app.Cfg.Shortcuts)
                if (s.On && s.IsClip && !s.Keys.IsEmpty && (best == null || Math.Abs(s.Seconds - 30) < Math.Abs(best.Seconds - 30))) best = s;
            return best;
        }

        private void MakeThumbs(List<string> clips)
        {
            List<string> todo = new List<string>();
            foreach (string c in clips) if (thumbsQueued.Add(c)) todo.Add(c);
            if (todo.Count == 0 || !Ffmpeg.Ready) return;
            ThreadPool.QueueUserWorkItem(delegate
            {
                foreach (string c in todo) Thumbs.Make(c);
                if (!IsDisposed) Rebuild();
            });
        }

        private void AddClipRow(Pane host, ClipFile c, int y, int width, int h, bool divider)
        {
            Palette p = Theme.P;
            ClipRow row = new ClipRow(sc, c, divider);
            row.Bounds = new Rectangle(0, y, width, h);
            row.Click += delegate { Program.OpenPath(c.Path); };
            host.Controls.Add(row);
            int right = width - D(12);
            IconButton del = new IconButton(sc, Glyphs.Trash, L.T("delete"), true, delegate
            {
                if (Dialogs.Confirm(this, L.T("delete"), L.F("confirmDeleteClip", Path.GetFileName(c.Path)), L.T("delete"), true)) app.DeleteClip(c.Path);
            });
            del.Location = new Point(right - del.Width, (h - del.Height) / 2);
            row.Controls.Add(del);
            IconButton folder = new IconButton(sc, Glyphs.Folder, L.T("showInFolder"), false, delegate { Program.ShowInFolder(c.Path); });
            folder.Location = new Point(del.Left - D(4) - folder.Width, del.Top);
            row.Controls.Add(folder);
            IconButton play = new IconButton(sc, Glyphs.Play, L.T("play"), false, delegate { Program.OpenPath(c.Path); });
            play.Location = new Point(folder.Left - D(4) - play.Width, del.Top);
            row.Controls.Add(play);
            row.TextRight = play.Left - D(10);
        }

        private void BuildShortcuts()
        {
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            Label head = Ui.Text(L.T("shortcuts"), Fonts.Head(16f * sc), p.Text, p.Bg);
            PillButton add = new PillButton(sc, "+  " + L.T("add"), true, delegate { Edit(-1); }, 36);
            add.Location = new Point(pad + cw - add.Width, pad);
            head.Location = new Point(pad + D(2), pad + (add.Height - head.PreferredHeight) / 2);
            content.Controls.Add(head);
            content.Controls.Add(add);

            Label foot = Ui.Text(L.F("keepHint", L.Last(app.Cfg.BufferSeconds)), Fonts.Body(13f * sc), p.Muted, p.Bg);
            foot.MaximumSize = new Size(cw - D(4), 0);
            foot.Location = new Point(pad + D(2), content.Height - pad - foot.PreferredHeight);
            content.Controls.Add(foot);

            Card list = new Card(sc);
            list.Bounds = new Rectangle(pad, add.Bottom + D(14), cw, foot.Top - D(14) - add.Bottom - D(14));
            content.Controls.Add(list);
            List<Shortcut> items = app.Cfg.Shortcuts;
            if (items.Count == 0)
            {
                Label e = Ui.Centered(L.T("noShortcuts"), Fonts.Body(14f * sc), p.Muted, p.Surface, list.Width - D(8), 0);
                e.Left = D(4);
                e.Top = (list.Height - e.Height) / 2;
                list.Controls.Add(e);
                return;
            }
            Pane host = new Pane();
            host.BackColor = p.Surface;
            host.Bounds = new Rectangle(D(5), D(5), list.Width - D(10), list.Height - D(10));
            host.AutoScroll = true;
            list.Controls.Add(host);
            int rowH = D(70);
            int inner = items.Count * rowH > host.Height ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
            for (int i = 0; i < items.Count; i++) AddShortcutRow(host, i, i * rowH, inner, rowH);
        }

        private void AddShortcutRow(Pane host, int index, int y, int width, int h)
        {
            Palette p = Theme.P;
            Shortcut s = app.Cfg.Shortcuts[index];
            ShortcutRow row = new ShortcutRow(sc, s, index > 0);
            row.Bounds = new Rectangle(0, y, width, h);
            row.Click += delegate { Edit(index); };
            host.Controls.Add(row);
            int right = width - D(12);
            IconButton del = new IconButton(sc, Glyphs.Trash, L.T("delete"), true, delegate
            {
                app.Cfg.Shortcuts.RemoveAt(index);
                Changed(true);
                Rebuild();
            });
            del.Location = new Point(right - del.Width, (h - del.Height) / 2);
            row.Controls.Add(del);
            IconButton edit = new IconButton(sc, Glyphs.Edit, L.T("editTitle"), false, delegate { Edit(index); });
            edit.Location = new Point(del.Left - D(4) - edit.Width, del.Top);
            row.Controls.Add(edit);
            Toggle on = new Toggle(sc, s.On);
            on.Location = new Point(edit.Left - D(12) - on.Width, (h - on.Height) / 2);
            on.Changed += delegate
            {
                s.On = on.Checked;
                Changed(true);
                row.Invalidate();
            };
            row.Controls.Add(on);
            row.TextRight = on.Left - D(12);
        }

        private void Changed(bool hotkeys)
        {
            app.Cfg.Save();
            if (hotkeys)
            {
                app.ApplyHotkeys();
                app.Rec.KeepSeconds = app.Cfg.BufferSeconds;
            }
        }

        private void Edit(int index)
        {
            editIndex = index;
            editing = index >= 0 ? app.Cfg.Shortcuts[index].Clone() : Shortcut.Make(30, "");
            if (index < 0)
            {
                foreach (int pr in Presets)
                {
                    bool used = false;
                    foreach (Shortcut s in app.Cfg.Shortcuts) if (s.Seconds == pr) used = true;
                    if (!used) { editing.Seconds = pr; break; }
                }
            }
            page = PageEdit;
            Rebuild();
        }

        private void BuildEdit()
        {
            if (editing == null) { editIndex = 0; editing = app.Cfg.Shortcuts.Count > 0 ? app.Cfg.Shortcuts[0].Clone() : Shortcut.Make(30, ""); if (app.Cfg.Shortcuts.Count == 0) editIndex = -1; }
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            Label head = Ui.Text(L.T(editIndex < 0 ? "newTitle" : "editTitle"), Fonts.Head(18f * sc), p.Text, p.Bg);
            head.Location = new Point(pad + D(2), pad);
            content.Controls.Add(head);

            Card card = new Card(sc);
            card.Bounds = new Rectangle(pad, head.Bottom + D(16), cw, D(250));
            content.Controls.Add(card);
            Label at = Ui.Text(L.T("action"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            string[] kinds = { "clip", "record", "pause" };
            Segmented kind = new Segmented(sc, new[] { L.T("actClip"), L.T("actRecord"), L.T("actPause") }, Math.Max(0, Array.IndexOf(kinds, editing.Kind)));
            kind.Location = new Point(cw - D(20) - kind.Width, D(16));
            at.Location = new Point(D(20), kind.Top + (kind.Height - at.PreferredHeight) / 2);
            card.Controls.Add(at);
            card.Controls.Add(kind);
            kind.Changed += delegate
            {
                int v;
                if (editSeconds != null && int.TryParse(editSeconds.Value, out v) && v >= 1 && v <= Settings.MaxSeconds) editing.Seconds = v;
                if (editKeys != null) editing.Keys = editKeys.Value;
                editing.Kind = kinds[kind.SelectedIndex];
                Rebuild();
            };
            card.Dividers.Add(kind.Bottom + D(16));
            editSeconds = null;
            editPresets = null;
            int ky = card.Dividers[0] + D(20);
            if (editing.IsClip)
            {
                Label lt = Ui.Text(L.T("length"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
                lt.Location = new Point(D(20), card.Dividers[0] + D(20));
                card.Controls.Add(lt);
                string[] labels = new string[Presets.Length];
                int sel = -1;
                for (int i = 0; i < Presets.Length; i++)
                {
                    labels[i] = L.Duration(Presets[i]);
                    if (Presets[i] == editing.Seconds) sel = i;
                }
                editPresets = new Segmented(sc, labels, sel);
                editPresets.Location = new Point(D(20), lt.Bottom + D(12));
                card.Controls.Add(editPresets);
                editSeconds = new TextField(sc, editing.Seconds.ToString(), D(92));
                editSeconds.Digits = true;
                editSeconds.Location = new Point(cw - D(20) - editSeconds.Width, editPresets.Top - 1);
                card.Controls.Add(editSeconds);
                Label secs = Ui.Text(L.T("seconds"), Fonts.Body(12.5f * sc), p.Muted, p.Surface);
                secs.Location = new Point(editSeconds.Left + D(2), lt.Top + (lt.PreferredHeight - secs.PreferredHeight) / 2);
                card.Controls.Add(secs);
                if (editPresets.Right > editSeconds.Left - D(12)) editSeconds.Top = editPresets.Bottom + D(10);
                editPresets.Changed += delegate
                {
                    editSeconds.Value = Presets[editPresets.SelectedIndex].ToString();
                };
                card.Dividers.Add(Math.Max(editPresets.Bottom, editSeconds.Bottom) + D(20));
                ky = card.Dividers[1] + D(20);
            }
            Label kt = Ui.Text(L.T("keys"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            kt.Location = new Point(D(20), ky);
            card.Controls.Add(kt);
            Label kh = Ui.Text(L.T("keysHint"), Fonts.Body(13f * sc), p.Muted, p.Surface);
            kh.Location = new Point(D(20), kt.Bottom + D(3));
            card.Controls.Add(kh);
            editKeys = new KeyBox(sc, editing.Keys);
            editKeys.Size = new Size(D(230), D(44));
            editKeys.Location = new Point(cw - D(20) - editKeys.Width, ky + (kt.PreferredHeight + D(3) + kh.PreferredHeight - editKeys.Height) / 2);
            editKeys.Recording += delegate(bool on) { app.SuspendHotkeys(on); };
            card.Controls.Add(editKeys);
            kh.MaximumSize = new Size(editKeys.Left - D(36), 0);
            card.Height = Math.Max(editKeys.Bottom, kh.Bottom) + D(22);

            editError = Ui.Text("", Fonts.Body(13.5f * sc), p.Danger, p.Bg);
            editError.Location = new Point(pad + D(2), card.Bottom + D(14));
            editError.MaximumSize = new Size(cw, 0);
            content.Controls.Add(editError);

            PillButton save = new PillButton(sc, L.T("save"), true, delegate { SaveEdit(); }, 44);
            save.Location = new Point(pad + cw - save.Width, card.Bottom + D(48));
            content.Controls.Add(save);
            PillButton cancel = new PillButton(sc, L.T("cancel"), false, delegate { Go(PageShortcuts); }, 44);
            cancel.Location = new Point(save.Left - D(10) - cancel.Width, save.Top);
            content.Controls.Add(cancel);
            if (editIndex >= 0)
            {
                PillButton del = new PillButton(sc, L.T("delete"), false, delegate
                {
                    app.Cfg.Shortcuts.RemoveAt(editIndex);
                    Changed(true);
                    Go(PageShortcuts);
                }, 44);
                del.Location = new Point(pad, save.Top);
                content.Controls.Add(del);
            }
            try { ActiveControl = editIndex < 0 ? (Control)editKeys : save; } catch { }
        }

        private void SaveEdit()
        {
            int secs = editing.Seconds;
            if (editing.IsClip && (!int.TryParse(editSeconds.Value, out secs) || secs < 1 || secs > Settings.MaxSeconds))
            {
                editError.Text = L.T("lengthRange");
                return;
            }
            HotkeySpec k = editKeys.Value;
            if (!k.IsEmpty)
                for (int i = 0; i < app.Cfg.Shortcuts.Count; i++)
                    if (i != editIndex && app.Cfg.Shortcuts[i].Keys.Serialize() == k.Serialize())
                    {
                        editError.Text = L.T("duplicateKey");
                        return;
                    }
            editing.Seconds = secs;
            editing.Keys = k;
            if (editIndex >= 0) app.Cfg.Shortcuts[editIndex] = editing;
            else app.Cfg.Shortcuts.Add(editing);
            app.Cfg.Shortcuts.Sort(delegate(Shortcut a, Shortcut b) { return a.Order.CompareTo(b.Order); });
            Changed(true);
            Go(PageShortcuts);
        }

        private void BuildSettings()
        {
            Palette p = Theme.P;
            int pad = Pad;
            string[] secs = { L.T("secGeneral"), L.T("secVideo"), L.T("secAudio"), L.T("secClips") };
            Segmented tabs = new Segmented(sc, secs, SettingsSection);
            tabs.Location = new Point(pad, pad);
            tabs.Changed += delegate { SettingsSection = tabs.SelectedIndex; Rebuild(); };
            content.Controls.Add(tabs);
            int top = tabs.Bottom + D(16);
            if (SettingsSection == 1) BuildVideo(top);
            else if (SettingsSection == 2) BuildAudio(top);
            else if (SettingsSection == 3) BuildClips(top);
            else BuildGeneral(top);
        }

        private Segmented Seg(string[] items, int selected, Action<int> changed)
        {
            Segmented s = new Segmented(sc, items, Math.Max(0, selected));
            s.Changed += delegate { changed(s.SelectedIndex); };
            return s;
        }

        private Toggle Tog(bool value, Action<bool> changed)
        {
            Toggle t = new Toggle(sc, value);
            t.Changed += delegate { changed(t.Checked); };
            return t;
        }

        private void CaptureCard() { app.Cfg.Save(); app.RestartSoon(); }

        private void BuildVideo(int top)
        {
            Settings c = app.Cfg;
            if (screens == null) screens = Screens.List();
            int[] hs = { D(64), D(70), D(64), D(64), D(64), D(70), D(64) };
            Card card = Rows(top, hs);
            string[] scr = new string[Math.Max(1, screens.Count)];
            int si = 0;
            ScreenInfo cur = Screens.Find(screens, c.Screen);
            for (int i = 0; i < screens.Count; i++)
            {
                scr[i] = Screens.Label(screens[i], i);
                if (screens[i] == cur) si = i;
            }
            if (screens.Count == 0) scr[0] = L.T("errNoScreen");
            Choice screen = new Choice(sc, scr, si, D(250));
            screen.Changed += delegate
            {
                if (screens.Count == 0) return;
                c.Screen = screens[screen.SelectedIndex].Device;
                CaptureCard();
                Rebuild();
            };
            string[] modes = { "screen", "window" };
            Row(card, 0, hs[0], L.T("capture"), null, Seg(new[] { L.T("captureScreen"), L.T("captureWindow") }, c.WindowMode ? 1 : 0, delegate(int i)
            {
                c.CaptureMode = modes[i];
                if (c.WindowMode && string.IsNullOrEmpty(c.WindowExe))
                {
                    WinInfo big = null;
                    foreach (WinInfo wi in AppWindows.List())
                        if (!wi.Minimized && (big == null || (long)wi.Width * wi.Height > (long)big.Width * big.Height)) big = wi;
                    if (big != null) { c.WindowExe = big.Exe; c.WindowName = big.Name; }
                }
                CaptureCard();
                Rebuild();
            }), Color.Empty);
            if (!c.WindowMode) Row(card, Offset(hs, 1), hs[1], L.T("screen"), null, screen, Color.Empty);
            else
            {
                screen.Dispose();
                List<WinInfo> wins = AppWindows.List();
                List<string> labels = new List<string>();
                List<WinInfo> map = new List<WinInfo>();
                bool open = false;
                foreach (WinInfo wi in wins) if (AppAudio.Key(wi.Exe) == AppAudio.Key(c.WindowExe)) open = true;
                if (!open && c.WindowExe != "") { labels.Add(L.F("windowClosed", c.WindowName)); map.Add(null); }
                int ws = 0;
                foreach (WinInfo wi in wins)
                {
                    if (AppAudio.Key(wi.Exe) == AppAudio.Key(c.WindowExe)) ws = labels.Count;
                    labels.Add(wi.Name);
                    map.Add(wi);
                }
                if (labels.Count == 0) { labels.Add(L.T("noWindows")); map.Add(null); }
                Choice wc = new Choice(sc, labels.ToArray(), ws, D(250));
                wc.Changed += delegate
                {
                    WinInfo wi = map[wc.SelectedIndex];
                    if (wi == null) return;
                    c.WindowExe = wi.Exe;
                    c.WindowName = wi.Name;
                    CaptureCard();
                    Rebuild();
                };
                Row(card, Offset(hs, 1), hs[1], L.T("window"), c.WindowExe == "" ? L.T("windowNone") : !open ? L.T("windowClosedHint") : null, wc, Color.Empty);
            }
            Row(card, Offset(hs, 2), hs[2], L.T("fps"), null, Seg(new[] { "30", "60" }, c.Fps == 30 ? 0 : 1, delegate(int i) { c.Fps = i == 0 ? 30 : 60; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] q = { "low", "medium", "high", "max" };
            Row(card, Offset(hs, 3), hs[3], L.T("quality"), null, Seg(new[] { L.T("qLow"), L.T("qMedium"), L.T("qHigh"), L.T("qMax") }, Array.IndexOf(q, c.Quality), delegate(int i) { c.Quality = q[i]; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] r = { "native", "1080", "720" };
            Row(card, Offset(hs, 4), hs[4], L.T("resolution"), null, Seg(new[] { L.T("resNative"), "1080p", "720p" }, Array.IndexOf(r, c.Resolution), delegate(int i) { c.Resolution = r[i]; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] e = { "auto", "gpu", "cpu" };
            string now = app.State == RecState.Running ? L.F("encHint", app.Rec.EncoderName == "cpu" ? L.T("encoderCpu") : L.T("encoderGpu")) : null;
            Row(card, Offset(hs, 5), hs[5], L.T("encoder"), now, Seg(new[] { L.T("encAuto"), L.T("encoderGpu"), L.T("encoderCpu") }, Array.IndexOf(e, c.Encoder), delegate(int i) { c.Encoder = e[i]; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 6), hs[6], L.T("cursor"), null, Tog(c.Cursor, delegate(bool v) { c.Cursor = v; CaptureCard(); }), Color.Empty);

            long bytes = Estimate(c, cur);
            Label foot = Ui.Text(L.F("memoryUse", L.Size(bytes), L.Duration(c.BufferSeconds)) + (c.Resolution != "native" ? "  " + L.T("resHint") : ""), Fonts.Body(13f * sc), Theme.P.Muted, Theme.P.Bg);
            foot.MaximumSize = new Size(Cw - D(4), 0);
            foot.Location = new Point(Pad + D(2), card.Bottom + D(14));
            content.Controls.Add(foot);
        }

        private static long Estimate(Settings c, ScreenInfo s)
        {
            int w = s == null ? 1920 : s.Width, h = s == null ? 1080 : s.Height;
            int target = c.Resolution == "1080" ? 1080 : c.Resolution == "720" ? 720 : 0;
            if (target > 0 && h > target) { w = w * target / h; h = target; }
            double baseRate = c.Quality == "low" ? 6 : c.Quality == "high" ? 20 : c.Quality == "max" ? 35 : 12;
            double factor = Math.Pow((double)w * h * c.Fps / (1920.0 * 1080 * 60), 0.75);
            double kbps = Math.Max(1500, baseRate * 1000 * Math.Max(0.3, factor)) + (c.SystemAudio || c.Mic ? 320 : 0);
            return (long)(kbps * 1000 / 8 * (c.BufferSeconds + 3));
        }

        private void BuildAudio(int top)
        {
            Settings c = app.Cfg;
            if (renderDevices == null) renderDevices = AudioDevices.List(AudioDevices.Render);
            if (captureDevices == null) captureDevices = AudioDevices.List(AudioDevices.Capture);
            int[] hs = { D(66), D(60), D(60), D(70), D(66), D(60), D(60), D(72) };
            Card card = Rows(top, hs);
            Row(card, 0, hs[0], L.T("systemAudio"), L.T("systemAudioHint"), Tog(c.SystemAudio, delegate(bool v) { c.SystemAudio = v; CaptureCard(); Rebuild(); }), Color.Empty);
            Row(card, Offset(hs, 1), hs[1], L.T("device"), null, DeviceChoice(renderDevices, c.SystemDevice, c.SystemAudio, delegate(string id) { c.SystemDevice = id; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("systemVolume"), null, Volume(c.SystemGain, 200, c.SystemAudio, delegate(int v) { c.SystemGain = v; }), Color.Empty);
            PillButton apps = new PillButton(sc, L.T("adjust"), false, delegate { AppSounds.Show(this, sc, app); Rebuild(); }, 34);
            apps.Enabled = c.SystemAudio && AppAudio.Supported;
            Row(card, Offset(hs, 3), hs[3], L.T("appSounds"), AppSounds.Hint(c), apps, Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("mic"), L.T("micHint"), Tog(c.Mic, delegate(bool v) { c.Mic = v; CaptureCard(); Rebuild(); }), Color.Empty);
            Row(card, Offset(hs, 5), hs[5], L.T("device"), null, DeviceChoice(captureDevices, c.MicDevice, c.Mic, delegate(string id) { c.MicDevice = id; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 6), hs[6], L.T("micVolume"), null, Volume(c.MicGain, 300, c.Mic, delegate(int v) { c.MicGain = v; }), Color.Empty);
            Toggle sep = Tog(c.SeparateTracks, delegate(bool v) { c.SeparateTracks = v; CaptureCard(); });
            sep.Enabled = c.Mic && c.SystemAudio;
            Row(card, Offset(hs, 7), hs[7], L.T("separate"), L.T("separateHint"), sep, Color.Empty);
        }

        private Slider Volume(int value, int max, bool enabled, Action<int> set)
        {
            Slider s = new Slider(sc, 0, max, 5, value, D(270));
            s.Enabled = enabled;
            s.Changed += delegate { set(s.Value); app.Rec.SetGains(app.Cfg.SystemGain, app.Cfg.MicGain); };
            s.Committed += delegate { app.Cfg.Save(); };
            return s;
        }

        private Choice DeviceChoice(List<AudioDevice> list, string current, bool enabled, Action<string> changed)
        {
            string[] names = new string[list.Count + 1];
            names[0] = L.T("defaultDevice");
            int sel = 0;
            for (int i = 0; i < list.Count; i++)
            {
                names[i + 1] = list[i].Name;
                if (list[i].Id == current) sel = i + 1;
            }
            Choice ch = new Choice(sc, names, sel, D(270));
            ch.Enabled = enabled;
            ch.Changed += delegate { changed(ch.SelectedIndex == 0 ? "" : list[ch.SelectedIndex - 1].Id); };
            return ch;
        }

        private void BuildClips(int top)
        {
            Settings c = app.Cfg;
            int[] hs = { D(76), D(76), D(76), D(64), D(64), D(76) };
            Card card = Rows(top, hs);
            Pane folderBox = new Pane();
            folderBox.BackColor = Theme.P.Surface;
            PillButton changeF = new PillButton(sc, L.T("change"), false, delegate { PickClipFolder(); }, 34);
            IconButton openF = new IconButton(sc, Glyphs.Folder, L.T("openFolder"), false, delegate { app.OpenFolder(); });
            folderBox.Size = new Size(changeF.Width + D(6) + openF.Width, Math.Max(changeF.Height, openF.Height));
            openF.Location = new Point(0, (folderBox.Height - openF.Height) / 2);
            changeF.Location = new Point(openF.Right + D(6), (folderBox.Height - changeF.Height) / 2);
            folderBox.Controls.Add(openF);
            folderBox.Controls.Add(changeF);
            Row(card, 0, hs[0], L.T("folder"), c.ClipFolder, folderBox, Color.Empty);
            Row(card, Offset(hs, 1), hs[1], L.T("format"), L.T("formatHint"), Seg(new[] { "MP4", "MKV" }, c.Format == "mkv" ? 1 : 0, delegate(int i) { c.Format = i == 1 ? "mkv" : "mp4"; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("nameAfterApp"), L.T("nameAfterAppHint"), Tog(c.NameAfterApp, delegate(bool v) { c.NameAfterApp = v; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 3), hs[3], L.T("sound"), null, Tog(c.Sound, delegate(bool v) { c.Sound = v; c.Save(); if (v) Chime.Play(true); }), Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("message"), null, Tog(c.Message, delegate(bool v) { c.Message = v; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 5), hs[5], L.T("countdown"), L.T("countdownHint"), Tog(c.Countdown, delegate(bool v) { c.Countdown = v; c.Save(); }), Color.Empty);
            string free = app.SpaceText();
            if (free.Length == 0) return;
            Label foot = Ui.Text(L.Cap(free), Fonts.Body(13f * sc), Theme.P.Muted, Theme.P.Bg);
            foot.MaximumSize = new Size(Cw - D(4), 0);
            foot.Location = new Point(Pad + D(2), card.Bottom + D(14));
            content.Controls.Add(foot);
        }

        private void PickClipFolder()
        {
            using (FolderBrowserDialog d = new FolderBrowserDialog())
            {
                d.Description = L.T("pickFolder");
                d.SelectedPath = app.Cfg.ClipFolder;
                d.ShowNewFolderButton = true;
                if (d.ShowDialog(this) != DialogResult.OK) return;
                app.Cfg.Folder = string.Equals(d.SelectedPath, Settings.DefaultFolder, StringComparison.OrdinalIgnoreCase) ? "" : d.SelectedPath;
                app.Cfg.Save();
                Log.Info("Clips folder: " + app.Cfg.ClipFolder);
                Rebuild();
            }
        }

        private void BuildGeneral(int top)
        {
            Settings c = app.Cfg;
            Palette p = Theme.P;
            int[] hs = Program.IsExe && !Program.Packaged ? new[] { D(64), D(64), D(76), D(76), D(64) } : new[] { D(64), D(64), D(76), D(76), D(64), D(76) };
            Card card = Rows(top, hs);
            Row(card, 0, hs[0], L.T("language"), null, Seg(new[] { "English", "Français" }, c.Language == "fr" ? 1 : 0, delegate(int i) { app.SetLanguage(i == 1 ? "fr" : "en"); }), Color.Empty);
            string[] th = { "light", "system", "dark" };
            Row(card, Offset(hs, 1), hs[1], L.T("theme"), null, Seg(new[] { L.T("themeLight"), L.T("themeSystem"), L.T("themeDark") }, Array.IndexOf(th, c.Theme), delegate(int i) { app.SetTheme(th[i]); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("startup"), L.T("startupHint"), Tog(c.StartWithWindows, delegate(bool v) { c.StartWithWindows = v; c.Save(); Startup.Set(v); }), Color.Empty);
            string ver = Ffmpeg.Ready ? "FFmpeg " + Ffmpeg.Version : L.T("ffMissing");
            Row(card, Offset(hs, 3), hs[3], L.T("ffmpeg"), ver, new PillButton(sc, L.T("change"), false, delegate { app.PickFfmpeg(this); }, 34), Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("logs"), null, new PillButton(sc, L.T("open"), false, delegate { Directory.CreateDirectory(Program.LogsDir); Program.OpenPath(Program.LogsDir); }, 34), Color.Empty);
            if (Program.Packaged) Row(card, Offset(hs, 5), hs[5], L.T("wDesktop"), null, Tog(Install.StoreShortcut, delegate(bool v) { Install.SetStoreShortcut(v); }), Color.Empty);
            else if (Program.IsExe) { }
            else if (Install.IsInstalledCopy)
            {
                PillButton un = new PillButton(sc, L.T("uninstall"), false, delegate { Uninstall(); }, 34);
                Row(card, Offset(hs, 5), hs[5], L.T("uninstallTitle"), L.T("uninstallHint"), un, Color.Empty);
            }
            else
            {
                PillButton inst = new PillButton(sc, L.T("install"), true, delegate { InstallNow(); }, 34);
                Row(card, Offset(hs, 5), hs[5], L.T("installTitle"), L.T("installHint"), inst, Color.Empty);
            }
        }

        private void Uninstall()
        {
            if (!Dialogs.Confirm(this, L.T("uninstallTitle"), L.F("uninstallAsk", app.Cfg.ClipFolder), L.T("uninstall"), true)) return;
            Install.Uninstall();
            Dialogs.Info(this, L.T("uninstallTitle"), L.F("uninstallDone", app.Cfg.ClipFolder));
            app.ExitApp();
        }

        private void InstallNow()
        {
            string installed;
            DialogResult r;
            using (WelcomeForm w = new WelcomeForm(app.Cfg))
            {
                w.StartPosition = FormStartPosition.CenterParent;
                r = w.ShowDialog(this);
                installed = w.InstalledScript;
            }
            if (r != DialogResult.OK) return;
            if (installed != null)
            {
                Install.Launch(installed);
                app.ExitApp();
            }
            else Rebuild();
        }

        private void BuildAbout()
        {
            Palette p = Theme.P;
            int w = content.Width;
            ImageBox big = new ImageBox(sc, Icons.App(D(96), Mark.Ready));
            big.Location = new Point((w - big.Width) / 2, D(48));
            content.Controls.Add(big);
            Label name = Ui.Centered("Hindreel", Fonts.Head(28f * sc), p.Text, p.Bg, w, big.Bottom + D(18));
            content.Controls.Add(name);
            Label ver = Ui.Centered(L.F("versionLabel", Program.Version), Fonts.Body(14f * sc), p.Muted, p.Bg, w, name.Bottom + D(2));
            content.Controls.Add(ver);
            Label about = Ui.Centered(L.T("about"), Fonts.Body(15f * sc), p.Text, p.Bg, w - D(120), ver.Bottom + D(22));
            about.Left = D(60);
            content.Controls.Add(about);
            Label ff = Ui.Centered(L.T("ffCredit"), Fonts.Body(13f * sc), p.Muted, p.Bg, w - D(120), about.Bottom + D(26));
            ff.Left = D(60);
            content.Controls.Add(ff);
            NovaLink nova = new NovaLink(sc, "NovaFox", L.T("novaSub"));
            nova.Location = new Point((w - nova.Width) / 2, content.Height - D(28) - nova.Height);
            content.Controls.Add(nova);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && logo != null) logo.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class StatusDot : Painted
    {
        private Mark mark;

        public StatusDot(float sc, int size, Mark mark) : base(sc)
        {
            this.mark = mark;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Cursor = Cursors.Default;
            Size = new Size(D(size), D(size));
        }

        public Mark Mark
        {
            get { return mark; }
            set { if (mark != value) { mark = value; Invalidate(); } }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            Color circle = mark == Mark.Ready || mark == Mark.Saving ? Theme.Charcoal : mark == Mark.Problem ? p.OrangeSoft : p.HoverFill;
            using (SolidBrush br = new SolidBrush(circle)) g.FillEllipse(br, 0, 0, Width - 1, Height - 1);
            float s = Width * 0.86f;
            if (mark == Mark.Off && Width > D(30) && Program.App != null && Program.App.Cfg.Paused)
            {
                Icons.Draw(g, Glyphs.Pause, new RectangleF((Width - s * 0.5f) / 2f, (Height - s * 0.5f) / 2f, s * 0.5f, s * 0.5f), p.Faint, 2f * Sc);
                return;
            }
            Icons.DrawReel(g, new RectangleF((Width - s) / 2f, (Height - s) / 2f, s, s), mark);
        }
    }

    internal sealed class ClipRow : HoverRow
    {
        private readonly ClipFile clip;
        private readonly bool divider;
        private Image thumb;
        public int TextRight;

        public ClipRow(float sc, ClipFile clip, bool divider) : base(sc)
        {
            this.clip = clip;
            this.divider = divider;
            try
            {
                string t = Thumbs.For(clip.Path);
                if (File.Exists(t)) thumb = Image.FromStream(new MemoryStream(File.ReadAllBytes(t)));
            }
            catch { thumb = null; }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            PaintBase(g);
            if (divider && !Hot)
                using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(Sc))))
                    g.DrawLine(pen, D(14), 0, Width - D(14), 0);
            RectangleF box = new RectangleF(D(14), (Height - D(54)) / 2f, D(96), D(54));
            using (GraphicsPath path = Icons.Rounded(box, 8 * Sc))
            {
                using (SolidBrush br = new SolidBrush(Theme.Charcoal)) g.FillPath(br, path);
                if (thumb != null)
                {
                    Region old = g.Clip;
                    g.SetClip(path);
                    float r = Math.Max(box.Width / thumb.Width, box.Height / thumb.Height);
                    float w = thumb.Width * r, h = thumb.Height * r;
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.DrawImage(thumb, box.X + (box.Width - w) / 2f, box.Y + (box.Height - h) / 2f, w, h);
                    g.Clip = old;
                }
                else Icons.Draw(g, Glyphs.Film, RectangleF.Inflate(box, -D(28), -D(10)), Theme.Grey, 1.6f * Sc);
            }
            int tx = (int)box.Right + D(14);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width - D(12)) - tx);
            string name = Path.GetFileNameWithoutExtension(clip.Path);
            TextRenderer.DrawText(g, name, Fonts.Strong(14f * Sc), new Rectangle(tx, D(17), tw, D(22)), p.Text,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
            string when = clip.Time.Date == DateTime.Today ? clip.Time.ToString("HH:mm") : (L.Lang == "fr" ? clip.Time.ToString("dd/MM HH:mm") : clip.Time.ToString("MMM d, HH:mm", System.Globalization.CultureInfo.GetCultureInfo("en-US")));
            TextRenderer.DrawText(g, L.Size(clip.Bytes) + ", " + when + ", " + Path.GetExtension(clip.Path).TrimStart('.').ToUpperInvariant(), Fonts.Body(13f * Sc),
                new Rectangle(tx, D(40), tw, D(20)), p.Muted, TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && thumb != null) thumb.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class ShortcutRow : HoverRow
    {
        private readonly Shortcut s;
        private readonly bool divider;
        public int TextRight;

        public ShortcutRow(float sc, Shortcut s, bool divider) : base(sc)
        {
            this.s = s;
            this.divider = divider;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            PaintBase(g);
            if (divider && !Hot)
                using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(Sc))))
                    g.DrawLine(pen, D(14), 0, Width - D(14), 0);
            Font bf = Fonts.Head(15f * Sc);
            RectangleF b = new RectangleF(D(14), (Height - D(40)) / 2f, D(76), D(40));
            using (GraphicsPath path = Icons.Rounded(b, 10 * Sc))
            using (SolidBrush br = new SolidBrush(s.On ? p.OrangeSoft : p.HoverFill))
                g.FillPath(br, path);
            Color bc = s.On ? p.Text : p.Faint;
            if (s.IsClip)
                TextRenderer.DrawText(g, L.Duration(s.Seconds), bf, Rectangle.Round(b), bc,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            else if (s.Kind == "record")
            {
                Font rf = Fonts.Head(13f * Sc);
                Size ts = TextRenderer.MeasureText(g, L.T("badgeRec"), rf, Size.Empty, TextFormatFlags.NoPadding);
                float dd = D(10), gap = D(6), total = dd + gap + ts.Width;
                float x0 = b.X + (b.Width - total) / 2f;
                using (SolidBrush rb = new SolidBrush(s.On ? Color.FromArgb(0xE5, 0x48, 0x48) : p.Faint))
                    g.FillEllipse(rb, x0, b.Y + (b.Height - dd) / 2f, dd, dd);
                TextRenderer.DrawText(g, L.T("badgeRec"), rf, new Point((int)(x0 + dd + gap), (int)(b.Y + (b.Height - ts.Height) / 2f)), bc, TextFormatFlags.NoPadding);
            }
            else
                using (SolidBrush pb = new SolidBrush(bc))
                {
                    float bw = D(5), bh = D(16), cx = b.X + b.Width / 2f, cy = b.Y + b.Height / 2f;
                    using (GraphicsPath l = Icons.Rounded(new RectangleF(cx - bw - D(2.5f), cy - bh / 2f, bw, bh), 2 * Sc)) g.FillPath(pb, l);
                    using (GraphicsPath r = Icons.Rounded(new RectangleF(cx + D(2.5f), cy - bh / 2f, bw, bh), 2 * Sc)) g.FillPath(pb, r);
                }
            int tx = (int)b.Right + D(16);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width) - tx);
            string title = s.IsClip ? L.Cap(L.F("saveLastN", L.Last(s.Seconds))) : L.T(s.Kind == "record" ? "kindRecord" : "kindPause");
            TextRenderer.DrawText(g, title, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(14), tw, D(22)), s.On ? p.Text : p.Muted,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
            string keys = s.Keys.IsEmpty ? L.T("noKey") : s.Keys.Display();
            Color kc = p.Muted;
            if (s.Taken && s.On) { keys += "  " + L.T("keyTaken"); kc = p.Danger; }
            TextRenderer.DrawText(g, keys, Fonts.Body(13f * Sc), new Rectangle(tx, D(37), tw, D(20)), kc,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
        }
    }
}
'@,
@'
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace Hindreel
{
    [StructLayout(LayoutKind.Sequential)]
    internal struct RECT
    {
        public int Left, Top, Right, Bottom;
        public int Width { get { return Right - Left; } }
        public int Height { get { return Bottom - Top; } }
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    internal struct SIZE { public int Cx, Cy; }

    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    internal struct BLENDFUNCTION
    {
        public byte BlendOp, BlendFlags, SourceConstantAlpha, AlphaFormat;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    internal struct MONITORINFOEX
    {
        public int Size;
        public RECT Monitor;
        public RECT Work;
        public uint Flags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Device;
    }

    internal static class Native
    {
        [DllImport("user32.dll")]
        public static extern bool SetWindowDisplayAffinity(IntPtr hwnd, uint affinity);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        public static extern bool GetDiskFreeSpaceEx(string dir, out ulong available, out ulong total, out ulong free);

        public const uint MOD_ALT = 1, MOD_CONTROL = 2, MOD_SHIFT = 4, MOD_WIN = 8, MOD_NOREPEAT = 0x4000;
        public const int WM_HOTKEY = 0x312, WM_NCLBUTTONDOWN = 0xA1, HTCAPTION = 2, WM_DPICHANGED = 0x2E0;

        [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
        [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(POINT p, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool GetMonitorInfo(IntPtr monitor, ref MONITORINFOEX info);
        [DllImport("shcore.dll")] public static extern int GetDpiForMonitor(IntPtr monitor, int type, out uint dpiX, out uint dpiY);
        [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
        [DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(int processId);
        [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr hwnd, int id, uint mods, uint key);
        [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr hwnd, int id);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
        [DllImport("user32.dll")] public static extern bool ReleaseCapture();
        [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr hwnd, int msg, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] public static extern short GetKeyState(int key);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
        [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
        [DllImport("user32.dll")] public static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr dst, ref POINT pos, ref SIZE size, IntPtr src, ref POINT srcPos, int key, ref BLENDFUNCTION blend, int flags);
        [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr hwnd);
        [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr hwnd, IntPtr hdc);
        [DllImport("gdi32.dll")] public static extern IntPtr CreateCompatibleDC(IntPtr hdc);
        [DllImport("gdi32.dll")] public static extern bool DeleteDC(IntPtr hdc);
        [DllImport("gdi32.dll")] public static extern IntPtr SelectObject(IntPtr hdc, IntPtr obj);
        [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr obj);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern bool QueryFullProcessImageName(IntPtr process, int flags, StringBuilder name, ref int size);
        [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(int access, bool inherit, uint pid);
        [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32.dll")] public static extern bool SetProcessWorkingSetSize(IntPtr process, IntPtr min, IntPtr max);
    }

    internal sealed class MonitorInfo
    {
        public IntPtr Handle;
        public RECT Bounds;
        public RECT Work;
        public int Dpi = 96;
    }

    internal static class Monitors
    {
        private static MonitorInfo Describe(IntPtr h)
        {
            MONITORINFOEX info = new MONITORINFOEX();
            info.Size = Marshal.SizeOf(typeof(MONITORINFOEX));
            if (!Native.GetMonitorInfo(h, ref info)) return null;
            MonitorInfo m = new MonitorInfo();
            m.Handle = h;
            m.Bounds = info.Monitor;
            m.Work = info.Work;
            try
            {
                uint dx, dy;
                if (Native.GetDpiForMonitor(h, 0, out dx, out dy) == 0 && dx > 0) m.Dpi = (int)dx;
            }
            catch { }
            return m;
        }

        public static MonitorInfo AtCursor()
        {
            POINT p;
            if (!Native.GetCursorPos(out p)) p = new POINT();
            return Describe(Native.MonitorFromPoint(p, 2));
        }

        public static MonitorInfo OfForeground()
        {
            IntPtr w = Native.GetForegroundWindow();
            if (w == IntPtr.Zero) return AtCursor();
            return Describe(Native.MonitorFromWindow(w, 2)) ?? AtCursor();
        }
    }

    internal static class ActiveApp
    {
        private static readonly string[] Skip = { "explorer", "hindreel", "powershell", "conhost", "applicationframehost", "searchhost", "shellexperiencehost", "startmenuexperiencehost", "lockapp" };

        public static string Name()
        {
            try
            {
                IntPtr w = Native.GetForegroundWindow();
                if (w == IntPtr.Zero) return null;
                uint pid;
                Native.GetWindowThreadProcessId(w, out pid);
                if (pid == 0 || pid == (uint)Process.GetCurrentProcess().Id) return null;
                IntPtr h = Native.OpenProcess(0x1000, false, pid);
                if (h == IntPtr.Zero) return null;
                string path;
                try
                {
                    StringBuilder sb = new StringBuilder(1024);
                    int size = sb.Capacity;
                    if (!Native.QueryFullProcessImageName(h, 0, sb, ref size)) return null;
                    path = sb.ToString();
                }
                finally { Native.CloseHandle(h); }
                string stem = Path.GetFileNameWithoutExtension(path);
                foreach (string s in Skip) if (string.Equals(stem, s, StringComparison.OrdinalIgnoreCase)) return null;
                string name = null;
                try
                {
                    FileVersionInfo fv = FileVersionInfo.GetVersionInfo(path);
                    name = !string.IsNullOrEmpty(fv.ProductName) && fv.ProductName.Length <= 32 ? fv.ProductName : fv.FileDescription;
                }
                catch { }
                if (string.IsNullOrEmpty(name) || name.Length > 32) name = stem;
                return Clean(name);
            }
            catch { return null; }
        }

        public static string Clean(string s)
        {
            if (s == null) return null;
            StringBuilder sb = new StringBuilder();
            foreach (char c in s)
            {
                if (Array.IndexOf(Path.GetInvalidFileNameChars(), c) >= 0 || c == '.' && sb.Length == 0) continue;
                sb.Append(c);
            }
            string r = sb.ToString().Replace("(R)", "").Replace("(TM)", "").Replace("®", "").Replace("™", "").Trim();
            while (r.Contains("  ")) r = r.Replace("  ", " ");
            return r.Length == 0 ? null : r;
        }
    }
}
'@,
@'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class Osd : Form
    {
        private readonly Timer timer = new Timer();
        private Bitmap frame;
        private POINT at;
        private int alpha, hold;
        private bool fadingIn;

        public Osd()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            timer.Interval = 15;
            timer.Tick += Step;
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ExStyle |= 0x80000 | 0x80 | 0x8000000 | 0x20 | 0x8;
                return cp;
            }
        }

        protected override bool ShowWithoutActivation { get { return true; } }

        public void Flash(string text, bool ok, MonitorInfo m)
        {
            if (m == null) return;
            float sc = m.Dpi / 96f;
            if (frame != null) frame.Dispose();
            frame = Render(text, ok, sc);
            at.X = m.Work.Left + (m.Work.Width - frame.Width) / 2;
            at.Y = m.Work.Bottom - frame.Height - (int)(48 * sc);
            if (!IsHandleCreated) { CreateHandle(); try { Native.SetWindowDisplayAffinity(Handle, 0x11); } catch { } }
            alpha = fadingIn ? alpha : 0;
            fadingIn = true;
            hold = 1600;
            Push();
            Native.SetWindowPos(Handle, new IntPtr(-1), at.X, at.Y, frame.Width, frame.Height, 0x0010 | 0x0040);
            timer.Start();
        }

        private void Step(object sender, EventArgs e)
        {
            if (fadingIn)
            {
                alpha = Math.Min(255, alpha + 45);
                if (alpha >= 255) fadingIn = false;
                Push();
                return;
            }
            if (hold > 0) { hold -= timer.Interval; return; }
            alpha -= 18;
            if (alpha <= 0)
            {
                alpha = 0;
                timer.Stop();
                Native.ShowWindow(Handle, 0);
                return;
            }
            Push();
        }

        private void Push()
        {
            if (frame == null) return;
            IntPtr screen = Native.GetDC(IntPtr.Zero);
            IntPtr mem = Native.CreateCompatibleDC(screen);
            IntPtr bmp = frame.GetHbitmap(Color.FromArgb(0));
            IntPtr old = Native.SelectObject(mem, bmp);
            try
            {
                SIZE size = new SIZE();
                size.Cx = frame.Width;
                size.Cy = frame.Height;
                POINT src = new POINT();
                POINT pos = at;
                BLENDFUNCTION blend = new BLENDFUNCTION();
                blend.SourceConstantAlpha = (byte)Math.Max(0, Math.Min(255, alpha));
                blend.AlphaFormat = 1;
                Native.UpdateLayeredWindow(Handle, screen, ref pos, ref size, mem, ref src, 0, ref blend, 2);
            }
            finally
            {
                Native.SelectObject(mem, old);
                Native.DeleteObject(bmp);
                Native.DeleteDC(mem);
                Native.ReleaseDC(IntPtr.Zero, screen);
            }
        }

        public static Bitmap Render(string text, bool ok, float sc)
        {
            Palette p = Theme.P;
            Font f = Fonts.Strong(16f * sc);
            SizeF ts;
            using (Bitmap probe = new Bitmap(1, 1))
            using (Graphics pg = Graphics.FromImage(probe))
            {
                pg.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                ts = pg.MeasureString(text, f, PointF.Empty, StringFormat.GenericTypographic);
            }
            int shadow = (int)(20 * sc);
            int h = (int)(56 * sc);
            int icon = (int)(34 * sc);
            int padL = (int)(11 * sc), gap = (int)(12 * sc), padR = (int)(24 * sc);
            int w = padL + icon + gap + (int)Math.Ceiling(ts.Width) + padR;
            Bitmap b = new Bitmap(w + 2 * shadow, h + 2 * shadow, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(b))
            {
                g.Clear(Color.Transparent);
                Icons.Smooth(g);
                RectangleF pill = new RectangleF(shadow, shadow, w, h);
                int layers = 10;
                for (int i = layers; i >= 1; i--)
                {
                    float grow = shadow * i / (float)layers;
                    RectangleF r = RectangleF.Inflate(pill, grow * 0.8f, grow * 0.8f);
                    r.Offset(0, 4 * sc);
                    int a = (int)((p.Dark ? 26 : 13) * (1f - (i - 1) / (float)layers));
                    using (GraphicsPath path = Icons.Rounded(r, r.Height / 2f))
                    using (SolidBrush br = new SolidBrush(Color.FromArgb(a, 0, 0, 0)))
                        g.FillPath(br, path);
                }
                using (GraphicsPath path = Icons.Rounded(pill, h / 2f))
                using (SolidBrush br = new SolidBrush(p.Surface))
                using (Pen pen = new Pen(p.Border, Math.Max(1f, sc)))
                {
                    g.FillPath(br, path);
                    g.DrawPath(pen, path);
                }
                RectangleF dot = new RectangleF(pill.X + padL, pill.Y + (h - icon) / 2f, icon, icon);
                Color circle = ok ? p.Orange : p.Danger;
                using (SolidBrush br = new SolidBrush(circle)) g.FillEllipse(br, dot);
                float ls = icon * 0.56f;
                RectangleF gl = new RectangleF(dot.X + (icon - ls) / 2f, dot.Y + (icon - ls) / 2f, ls, ls);
                if (ok) Icons.Draw(g, Glyphs.Check, gl, p.OnOrange, 2.4f * sc);
                else Icons.DrawClose(g, gl, Color.White, 2.4f * sc);
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                using (SolidBrush br = new SolidBrush(p.Text))
                    g.DrawString(text, f, br, dot.Right + gap, pill.Y + (h - ts.Height) / 2f, StringFormat.GenericTypographic);
            }
            return b;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                timer.Dispose();
                if (frame != null) frame.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}

namespace Hindreel
{
    internal static class Chime
    {
        private static System.Media.SoundPlayer ok, bad;

        public static void Play(bool success)
        {
            try
            {
                if (ok == null)
                {
                    ok = Make(new[] { 784.0, 1175.0 }, new[] { 0.0, 0.07 });
                    bad = Make(new[] { 392.0, 311.0 }, new[] { 0.0, 0.12 });
                }
                (success ? ok : bad).Play();
            }
            catch { }
        }

        private static System.Media.SoundPlayer Make(double[] notes, double[] starts)
        {
            int rate = 44100, n = (int)(rate * 0.45);
            System.IO.MemoryStream ms = new System.IO.MemoryStream();
            System.IO.BinaryWriter w = new System.IO.BinaryWriter(ms);
            w.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
            w.Write(36 + n * 2);
            w.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));
            w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16);
            w.Write(System.Text.Encoding.ASCII.GetBytes("data"));
            w.Write(n * 2);
            for (int i = 0; i < n; i++)
            {
                double t = (double)i / rate, v = 0;
                for (int k = 0; k < notes.Length; k++)
                {
                    double tt = t - starts[k];
                    if (tt < 0) continue;
                    double env = Math.Min(1, tt / 0.006) * Math.Exp(-tt * 9);
                    v += Math.Sin(2 * Math.PI * notes[k] * tt) * env * 0.22 + Math.Sin(4 * Math.PI * notes[k] * tt) * env * 0.04;
                }
                w.Write((short)Math.Max(-32767, Math.Min(32767, v * 32767)));
            }
            ms.Position = 0;
            System.Media.SoundPlayer p = new System.Media.SoundPlayer(ms);
            p.Load();
            return p;
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Hindreel")]
[assembly: AssemblyVersion("1.3.2.0")]

namespace Hindreel
{
    public static class Program
    {
        private const string Id = "Local\\Hindreel-5d2a9c17";
        internal static string Script;
        internal static string Root;
        internal static string AppDir;
        internal static TrayApp App;
        internal static Form Splash;
        internal static readonly bool Test = !string.IsNullOrEmpty(Environment.GetEnvironmentVariable("HINDREEL_HOME"));
        internal static bool IsExe;
        internal static string PackageFamily;
        internal static bool Packaged { get { return PackageFamily != null; } }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern int GetCurrentPackageFamilyName(ref uint length, StringBuilder name);

        private static string FindPackage()
        {
            try
            {
                uint len = 256;
                StringBuilder sb = new StringBuilder((int)len);
                return GetCurrentPackageFamilyName(ref len, sb) == 0 && sb.Length > 0 ? sb.ToString() : null;
            }
            catch { return null; }
        }

        public static string Version
        {
            get { Version v = typeof(Program).Assembly.GetName().Version; return v.Major + "." + v.Minor + "." + v.Build; }
        }

        internal static string AppRoot { get { return IsExe ? AppDir : Path.GetDirectoryName(AppDir); } }
        internal static string DataDir { get { return Path.Combine(Root, "data"); } }
        internal static string LogsDir { get { return Path.Combine(Root, "logs"); } }
        internal static string AssetsDir { get { return Path.Combine(AppRoot, "assets"); } }

        internal static string LauncherExe { get { return Path.Combine(Environment.SystemDirectory, "conhost.exe"); } }

        internal static string ArgsFor(string script)
        {
            return "--headless \"" + Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe") +
                   "\" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"";
        }

        internal static string LaunchCommand { get { return IsExe ? "\"" + Script + "\"" : "\"" + LauncherExe + "\" " + ArgsFor(Script); } }

        public static int RunFromExe(string exe, string[] args)
        {
            IsExe = true;
            PackageFamily = FindPackage();
            string home = null;
            if (PackageFamily != null) home = Path.Combine(Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Packages"), PackageFamily), "LocalState");
            if (PackageFamily != null && Startup.LaunchedByTask()) { string[] b = new string[(args ?? new string[0]).Length + 1]; if (args != null) args.CopyTo(b, 0); b[b.Length - 1] = "--autostart"; args = b; }
            return Run(exe, args, null, home);
        }

        public static int RunFromScript(string scriptPath, string[] args, object splash)
        {
            return Run(scriptPath, args, splash, null);
        }

        private static int Run(string scriptPath, string[] args, object splash, string fixedRoot)
        {
            Script = scriptPath;
            AppDir = Path.GetDirectoryName(scriptPath);
            Splash = splash as Form;
            string home = Environment.GetEnvironmentVariable("HINDREEL_HOME");
            Root = fixedRoot ?? (string.IsNullOrEmpty(home) ? AppRoot : home);
            try { Native.SetProcessDpiAwarenessContext(new IntPtr(-4)); } catch { }

            List<string> a = new List<string>(args ?? new string[0]);
            if (a.Contains("--exit")) { Signal(Id + "-exit"); return 0; }
            int render = a.IndexOf("--render-ui");
            if (render >= 0 && render + 1 < a.Count) { DevTools.Render(a[render + 1]); return 0; }
            int assets = a.IndexOf("--write-assets");
            if (assets >= 0 && assets + 1 < a.Count) { Install.WriteAssets(a[assets + 1]); return 0; }
            int tiles = a.IndexOf("--store-images");
            if (tiles >= 0 && tiles + 1 < a.Count) { Install.WriteStoreImages(a[tiles + 1]); return 0; }
            int test = a.IndexOf("--selftest");
            if (test >= 0) return DevTools.SelfTest(test + 1 < a.Count ? a[test + 1] : "");
            bool autostart = a.Contains("--autostart");

            try { Application.EnableVisualStyles(); } catch { }
            try { Application.SetCompatibleTextRenderingDefault(false); } catch { }
            try { Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException); } catch { }
            Application.ThreadException += delegate(object s, ThreadExceptionEventArgs e) { Log.Error("Unhandled: " + e.Exception); };
            AppDomain.CurrentDomain.UnhandledException += delegate(object s, UnhandledExceptionEventArgs e) { Log.Error("Fatal: " + e.ExceptionObject); };

            if (a.Contains("--uninstall"))
            {
                CloseSplash();
                Settings cfg = Settings.Load();
                L.Lang = cfg.Language;
                Theme.Apply(cfg.Theme);
                if (!Dialogs.Confirm(null, L.T("uninstallTitle"), L.F("uninstallAsk", cfg.ClipFolder), L.T("uninstall"), true)) return 0;
                Signal(Id + "-exit");
                WaitGone(8000);
                Install.Uninstall();
                Dialogs.Info(null, L.T("uninstallTitle"), L.F("uninstallDone", cfg.ClipFolder));
                return 0;
            }

            if (a.Contains("--wait")) WaitGone(10000);

            if (!autostart && IsRunning())
            {
                CloseSplash();
                Signal(Id + "-show");
                return 0;
            }

            if (!autostart && Install.NeedsWelcome)
            {
                Settings cfg = Settings.Load();
                L.Lang = cfg.Language;
                Theme.Apply(cfg.Theme);
                CloseSplash();
                string installed;
                DialogResult r = WelcomeForm.Ask(cfg, out installed);
                if (r != DialogResult.OK) return 0;
                if (installed != null)
                {
                    Install.Launch(installed);
                    return 0;
                }
            }

            bool created;
            using (Mutex mutex = new Mutex(true, Id, out created))
            {
                if (!created)
                {
                    CloseSplash();
                    if (!autostart) Signal(Id + "-show");
                    return 0;
                }
                using (EventWaitHandle show = new EventWaitHandle(false, EventResetMode.AutoReset, Id + "-show"))
                using (EventWaitHandle exit = new EventWaitHandle(false, EventResetMode.AutoReset, Id + "-exit"))
                {
                    TrayApp app = new TrayApp(!autostart, false);
                    App = app;
                    Thread watcher = new Thread(delegate()
                    {
                        try
                        {
                            WaitHandle[] handles = { show, exit };
                            while (true)
                            {
                                int i = WaitHandle.WaitAny(handles);
                                if (i == 0) app.Post(app.OpenWindow);
                                else { app.Post(app.ExitApp); return; }
                            }
                        }
                        catch { }
                    });
                    watcher.IsBackground = true;
                    watcher.Start();
                    Application.Run(app);
                    Environment.Exit(0);
                }
            }
            return 0;
        }

        internal static void CloseSplash()
        {
            Form s = Splash;
            Splash = null;
            if (s == null) return;
            try { s.Close(); s.Dispose(); } catch { }
        }

        internal static bool IsRunning()
        {
            try { using (Mutex.OpenExisting(Id)) return true; }
            catch { return false; }
        }

        private static void WaitGone(int ms)
        {
            Stopwatch sw = Stopwatch.StartNew();
            while (IsRunning() && sw.ElapsedMilliseconds < ms) Thread.Sleep(150);
        }

        internal static void Signal(string name)
        {
            try { Native.AllowSetForegroundWindow(-1); } catch { }
            try
            {
                using (EventWaitHandle ev = EventWaitHandle.OpenExisting(name)) ev.Set();
            }
            catch { }
        }

        internal static void OpenPath(string path)
        {
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(path);
                psi.UseShellExecute = true;
                Process.Start(psi);
            }
            catch (Exception ex) { Log.Warn("Open " + path + ": " + ex.Message); }
        }

        internal static void ShowInFolder(string file)
        {
            try { Process.Start("explorer.exe", "/select,\"" + file + "\""); }
            catch (Exception ex) { Log.Warn("Explorer: " + ex.Message); }
        }
    }

    internal static class Startup
    {
        private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
        private static string Name { get { return Program.Test ? "Hindreel-Test" : "Hindreel"; } }

        public static void Set(bool on)
        {
            if (Program.Packaged) { StoreCall("Set", on); return; }
            try
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RunKey))
                {
                    if (on) k.SetValue(Name, Program.LaunchCommand + " --autostart");
                    else if (k.GetValue(Name) != null) k.DeleteValue(Name, false);
                }
                Log.Info(on ? "Start with Windows on" : "Start with Windows off");
            }
            catch (Exception ex) { Log.Error("Could not update start with Windows: " + ex.Message); }
        }

        public static bool IsSet()
        {
            if (Program.Packaged) { object r = StoreCall("IsSet", null); return r is bool && (bool)r; }
            try
            {
                using (RegistryKey k = Registry.CurrentUser.OpenSubKey(RunKey))
                {
                    string v = k == null ? null : k.GetValue(Name) as string;
                    return v != null && v.IndexOf(Program.Script, StringComparison.OrdinalIgnoreCase) >= 0;
                }
            }
            catch { return false; }
        }

        public static bool LaunchedByTask() { object r = StoreCall("AtStartup", null); return r is bool && (bool)r; }

        private static object StoreCall(string name, object arg)
        {
            try
            {
                Type t = typeof(Program).Assembly.GetType("Hindreel.StoreTask");
                if (t == null) return null;
                MethodInfo m = t.GetMethod(name);
                return m.Invoke(null, m.GetParameters().Length == 0 ? null : new[] { arg });
            }
            catch (Exception ex) { Log.Warn("Startup task: " + (ex.InnerException ?? ex).Message); return null; }
        }

        public static void Remove()
        {
            if (Program.Packaged) return;
            try
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RunKey))
                    if (k.GetValue(Name) != null) k.DeleteValue(Name, false);
            }
            catch { }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text;
using System.Threading;

namespace Hindreel
{
    internal enum RecState { Off, NoFfmpeg, Starting, Running, Paused, Failed }

    internal sealed class ClipResult
    {
        public string Path;
        public double Seconds;
        public long Bytes;
        public string Error;
        public string App;
    }

    internal sealed class Chunk
    {
        public long Time;
        public int Session;
        public readonly List<byte[]> Blocks = new List<byte[]>();
        public int Length;
        public const int BlockSize = 1 << 16;

        public void Append(byte[] src, int offset, int count)
        {
            while (count > 0)
            {
                int inBlock = Length % BlockSize;
                if (inBlock == 0 && Blocks.Count * BlockSize == Length) Blocks.Add(new byte[BlockSize]);
                byte[] b = Blocks[Blocks.Count - 1];
                int n = Math.Min(count, BlockSize - inBlock);
                Buffer.BlockCopy(src, offset, b, inBlock, n);
                Length += n;
                offset += n;
                count -= n;
            }
        }

        public void WriteTo(Stream s, int length)
        {
            int left = length;
            foreach (byte[] b in Blocks)
            {
                if (left <= 0) break;
                int n = Math.Min(left, BlockSize);
                s.Write(b, 0, n);
                left -= n;
            }
        }
    }

    internal sealed class Recorder : IDisposable
    {
        private const int VideoPid = 0x100, PmtPid = 0x1000;
        private readonly object gate = new object();
        private readonly List<Chunk> chunks = new List<Chunk>();
        private readonly Dictionary<int, byte[]> headers = new Dictionary<int, byte[]>();
        private readonly Stopwatch clock = Stopwatch.StartNew();
        private readonly LinkedList<string> errLines = new LinkedList<string>();
        private Thread worker;
        private volatile bool stopping;
        private volatile int generation;
        private Process proc;
        private AudioSource sysAudio, micAudio;
        private Chunk current;
        private int session;
        private long bytesHeld;
        private int levelOk = -1;
        private string levelKey;

        public volatile RecState State = RecState.Off;
        public volatile string Error;
        public volatile string EncoderName = "";
        public volatile string Detail = "";
        public event Action Changed;

        public long MemoryBytes { get { lock (gate) return bytesHeld; } }

        public double BufferedSeconds
        {
            get
            {
                lock (gate)
                {
                    if (chunks.Count == 0) return 0;
                    return (clock.ElapsedMilliseconds - chunks[0].Time) / 1000.0;
                }
            }
        }

        public void SetGains(int system, int mic)
        {
            AudioSource s = sysAudio, m = micAudio;
            if (s != null) s.Gain = system / 100f;
            if (m != null) m.Gain = mic / 100f;
        }

        public void SetAppGains(Dictionary<string, float> gains)
        {
            AudioSource s = sysAudio;
            if (s != null) s.SetGains(gains);
        }

        public float SystemLevel { get { AudioSource a = sysAudio; return a == null ? 0 : a.Level; } }
        public float MicLevel { get { AudioSource a = micAudio; return a == null ? 0 : a.Level; } }

        private void Raise()
        {
            Action h = Changed;
            if (h != null) try { h(); } catch { }
        }

        private void SetState(RecState s, string error)
        {
            State = s;
            Error = error;
            Raise();
        }

        public void Restart(Settings cfg)
        {
            Stop(false);
            if (cfg.Paused)
            {
                Clear();
                SetState(RecState.Paused, null);
                return;
            }
            if (!Ffmpeg.Ready)
            {
                SetState(RecState.NoFfmpeg, null);
                return;
            }
            stopping = false;
            int gen = ++generation;
            Settings snap = cfg;
            worker = new Thread(delegate() { Loop(snap, gen); });
            worker.IsBackground = true;
            worker.Name = "Recorder";
            worker.Start();
        }

        public void Stop(bool clear)
        {
            stopping = true;
            generation++;
            KillProcess();
            Thread w = worker;
            if (w != null && w != Thread.CurrentThread) w.Join(4000);
            worker = null;
            if (clear) Clear();
            SetState(RecState.Off, null);
        }

        private void Clear()
        {
            lock (gate)
            {
                chunks.Clear();
                headers.Clear();
                current = null;
                bytesHeld = 0;
            }
        }

        private void KillProcess()
        {
            Process p = proc;
            proc = null;
            if (p != null)
            {
                try { if (!p.HasExited) p.Kill(); } catch { }
                try { p.WaitForExit(3000); } catch { }
                try { p.Dispose(); } catch { }
            }
            AudioSource s = Interlocked.Exchange(ref sysAudio, null);
            AudioSource m = Interlocked.Exchange(ref micAudio, null);
            if (s != null) try { s.Dispose(); } catch (Exception ex) { Log.Warn("Audio stop: " + ex.Message); }
            if (m != null) try { m.Dispose(); } catch (Exception ex) { Log.Warn("Audio stop: " + ex.Message); }
        }

        private void Loop(Settings cfg, int gen)
        {
            int failures = 0;
            SetState(RecState.Starting, null);
            List<Plan> plans;
            try { plans = MakePlans(cfg); }
            catch (Exception ex)
            {
                Log.Error("Plan: " + ex);
                SetState(RecState.Failed, ex.Message);
                return;
            }
            if (plans.Count == 0)
            {
                SetState(RecState.Failed, L.T("errNoScreen"));
                return;
            }
            string key = plans[0].Key;
            int level = levelKey == key && levelOk >= 0 ? Math.Min(levelOk, plans.Count - 1) : 0;
            if (cfg.WindowMode) Watch(cfg, gen);
            while (!stopping && gen == generation)
            {
                if (cfg.WindowMode)
                {
                    if (replanWin || AppWindows.Spot(AppWindows.Find(cfg.WindowExe)) != plans[0].Spot)
                    {
                        bool forced = replanWin;
                        replanWin = false;
                        switching = false;
                        try
                        {
                            List<Plan> fresh = MakePlans(cfg);
                            if (fresh.Count > 0) { plans = fresh; key = plans[0].Key; level = !forced && levelKey == key && levelOk >= 0 ? Math.Min(levelOk, plans.Count - 1) : 0; }
                        }
                        catch (Exception ex) { Log.Warn("Plan: " + ex.Message); }
                        Raise();
                    }
                }
                Plan plan = plans[level];
                activeSpot = plan.Spot;
                activeGfx = plan.Gfx;
                activeHwnd = plan.Hwnd;
                lastData = Environment.TickCount;
                bool produced;
                int code = RunOnce(cfg, plan, gen, out produced);
                if (stopping || gen != generation) return;
                if (produced)
                {
                    levelOk = level;
                    levelKey = key;
                    failures = 0;
                    if (switching) { switching = false; continue; }
                    Log.Warn("FFmpeg stopped (" + code + "), restarting: " + LastError());
                    SetState(RecState.Starting, null);
                    Sleep(1500, gen);
                    continue;
                }
                if (code == -4)
                {
                    SetState(RecState.Failed, L.T("errBlocked"));
                    return;
                }
                Log.Warn("Capture mode " + plan.Name + " failed (" + code + "): " + LastError());
                if (level < plans.Count - 1) { level++; continue; }
                failures++;
                SetState(RecState.Failed, Friendly(LastError()));
                Sleep(Math.Min(30000, 3000 * failures), gen);
                if (stopping || gen != generation) return;
                level = 0;
                SetState(RecState.Starting, null);
            }
        }

        private void Watch(Settings cfg, int gen)
        {
            Thread t = new Thread(delegate()
            {
                string last = null;
                int tick = 0;
                while (!stopping && gen == generation)
                {
                    Sleep(200, gen);
                    if (stopping || gen != generation || !cfg.WindowMode) return;
                    if (activeGfx)
                    {
                        AppWindows.Nudge(new IntPtr(activeHwnd));
                        if (Environment.TickCount - Interlocked.Read(ref lastData) > 5000)
                        {
                            lock (gfxBad) gfxBad.Add(activeHwnd);
                            Log.Warn("Window " + cfg.WindowExe + " sends no frames, recording its area of the screen instead");
                            switching = true;
                            replanWin = true;
                            lastData = Environment.TickCount;
                            KillProcess();
                            continue;
                        }
                    }
                    if (++tick % 5 != 0) continue;
                    string now = AppWindows.Spot(AppWindows.Find(cfg.WindowExe));
                    if (now == activeSpot || now != last) { last = now; continue; }
                    last = null;
                    switching = true;
                    Log.Info(now == "" ? "Window " + cfg.WindowExe + " closed or minimized, recording the screen" : "Window " + cfg.WindowExe + " moved or opened");
                    KillProcess();
                }
            });
            t.IsBackground = true;
            t.Name = "Window watch";
            t.Start();
        }

        private void Sleep(int ms, int gen)
        {
            for (int i = 0; i < ms / 100 && !stopping && gen == generation; i++) Thread.Sleep(100);
        }

        private string LastError()
        {
            lock (errLines)
            {
                StringBuilder sb = new StringBuilder();
                foreach (string l in errLines) sb.Append(l).Append(' ');
                return sb.ToString().Trim();
            }
        }

        private static string Friendly(string err)
        {
            if (string.IsNullOrEmpty(err)) return L.T("errCapture");
            if (err.Contains("DXGI_ERROR_UNSUPPORTED") || err.Contains("DuplicateOutput")) return L.T("errDuplicate");
            return L.T("errCapture");
        }

        private sealed class Plan
        {
            public string Name, Key, Args, Encoder;
            public string Spot = "";
            public long Hwnd;
            public bool Gfx;
        }

        public volatile bool WindowMissing;
        private volatile string activeSpot = "";
        private volatile bool switching;
        private volatile bool activeGfx, replanWin;
        private Recording rec;

        public Recording Rec { get { return rec; } }

        public string StartRecording(string folder, string format, string app)
        {
            lock (gate)
            {
                if (rec != null) return null;
                long free = Space.Free(folder);
                if (free >= 0 && free < Space.StartNeeds) return Space.Message(folder);
                try { rec = new Recording(folder, format, app); }
                catch (Exception ex)
                {
                    Log.Error("Recording start: " + ex.Message);
                    return Space.IsFull(ex) ? Space.Message(folder) : ex.Message;
                }
            }
            Log.Info("Recording started in " + folder);
            Raise();
            return null;
        }

        public void PauseRecording(bool on)
        {
            lock (gate) { if (rec == null) return; rec.SetPaused(on); }
            Log.Info(on ? "Recording paused" : "Recording resumed");
            Raise();
        }

        public ClipResult StopRecording()
        {
            Recording r;
            lock (gate)
            {
                r = rec;
                rec = null;
                if (r != null) r.Close();
            }
            Raise();
            if (r == null) return null;
            Log.Info("Recording stopped after " + r.Seconds.ToString("0.0", CultureInfo.InvariantCulture) + " s");
            return r.Finish();
        }
        private long activeHwnd, lastData;
        private readonly HashSet<long> gfxBad = new HashSet<long>();

        private List<Plan> MakePlans(Settings cfg)
        {
            List<Plan> plans = new List<Plan>();
            List<ScreenInfo> screens = Screens.List();
            ScreenInfo scr = Screens.Find(screens, cfg.Screen);
            if (scr == null) return plans;
            string vendor = Screens.Vendor(scr.VendorId);
            List<string> encs = new List<string>();
            if (cfg.Encoder != "cpu")
            {
                if (vendor != "" && Ffmpeg.HasEncoder(Codec(vendor))) encs.Add(vendor);
                if (Ffmpeg.HasEncoder("h264_mf")) encs.Add("windows");
            }
            int w = scr.Width, h = scr.Height;
            int target = cfg.Resolution == "1080" ? 1080 : cfg.Resolution == "720" ? 720 : 0;
            bool scale = target > 0 && h > target;
            if (scale)
            {
                w = (int)Math.Round(w * (double)target / h / 2) * 2;
                h = target;
            }
            int fps = cfg.Fps;
            double baseRate = cfg.Quality == "low" ? 6 : cfg.Quality == "high" ? 20 : cfg.Quality == "max" ? 35 : 12;
            double factor = Math.Pow((double)w * h * fps / (1920.0 * 1080 * 60), 0.75);
            int kbps = (int)Math.Max(1500, Math.Round(baseRate * 1000 * Math.Max(0.3, factor)));
            string src = "ddagrab=output_idx=" + scr.Output + ":framerate=" + fps + ":draw_mouse=" + (cfg.Cursor ? 1 : 0);
            string device = "-init_hw_device d3d11va=cb:" + scr.Adapter + " -filter_hw_device cb ";
            string key = scr.Device + "|" + w + "x" + h + "|" + fps + "|" + cfg.Encoder + "|" + cfg.Quality;
            string spot = "";
            string gfx = null;
            long hw = 0;
            WindowMissing = false;
            if (cfg.WindowMode)
            {
                WinInfo win = AppWindows.Find(cfg.WindowExe);
                ScreenInfo on = null;
                RECT cut = new RECT();
                if (win != null && !win.Minimized)
                {
                    long bestArea = 0;
                    foreach (ScreenInfo si in Screens.List())
                    {
                        int l = Math.Max(si.Bounds.Left, win.Rect.Left), t = Math.Max(si.Bounds.Top, win.Rect.Top);
                        int r = Math.Min(si.Bounds.Right, win.Rect.Right), b = Math.Min(si.Bounds.Bottom, win.Rect.Bottom);
                        long area = r > l && b > t ? (long)(r - l) * (b - t) : 0;
                        if (area > bestArea) { bestArea = area; on = si; cut.Left = l; cut.Top = t; cut.Right = r; cut.Bottom = b; }
                    }
                }
                if (on == null || cut.Width < 64 || cut.Height < 64) WindowMissing = true;
                else
                {
                    spot = AppWindows.Spot(win);
                    hw = win.Hwnd.ToInt64();
                    bool bad;
                    lock (gfxBad) bad = gfxBad.Contains(hw);
                    if (!bad && Ffmpeg.HasFilter("gfxcapture"))
                        gfx = "gfxcapture=hwnd=" + hw + ":max_framerate=" + fps + ":capture_cursor=" + (cfg.Cursor ? 1 : 0) + ":width=-2:height=-2:resize_mode=scale_aspect,fps=" + fps;
                    scr = on;
                    w = Math.Max(2, cut.Width / 2 * 2);
                    h = Math.Max(2, cut.Height / 2 * 2);
                    scale = target > 0 && h > target;
                    if (scale)
                    {
                        w = Math.Max(2, (int)Math.Round(w * (double)target / h / 2) * 2);
                        h = target;
                    }
                    factor = Math.Pow((double)w * h * fps / (1920.0 * 1080 * 60), 0.75);
                    kbps = (int)Math.Max(1500, Math.Round(baseRate * 1000 * Math.Max(0.3, factor)));
                    int cw = Math.Max(2, cut.Width / 2 * 2), ch = Math.Max(2, cut.Height / 2 * 2);
                    src = "ddagrab=output_idx=" + on.Output + ":framerate=" + fps + ":draw_mouse=" + (cfg.Cursor ? 1 : 0) +
                        ":offset_x=" + (cut.Left - on.Bounds.Left) + ":offset_y=" + (cut.Top - on.Bounds.Top) + ":video_size=" + cw + "x" + ch;
                    device = "-init_hw_device d3d11va=cb:" + on.Adapter + " -filter_hw_device cb ";
                    key = "window|" + AppAudio.Key(cfg.WindowExe) + "|" + on.Device + "|" + cut.Left + "," + cut.Top + "|" + w + "x" + h + "|" + fps + "|" + cfg.Encoder + "|" + cfg.Quality;
                    Log.Info("Capturing window " + cfg.WindowExe + " at " + cut.Left + "," + cut.Top + " (" + cw + " x " + ch + ") on " + on.Device);
                }
            }

            List<string> sources = new List<string>();
            if (gfx != null) sources.Add(gfx);
            sources.Add(src);
            foreach (string s in sources)
            {
                bool isGfx = s == gfx;
                string tag = isGfx ? "window " : cfg.WindowMode && spot != "" ? "area " : "";
                int first = plans.Count;
                foreach (string e in encs)
                    if (!scale && e != "intel")
                        plans.Add(MakePlan(tag + e + " direct", key, device, s, EncoderArgs(e, kbps, fps), e));
                foreach (string e in encs)
                {
                    string down = s + ",hwdownload,format=bgra" + (scale ? ",scale=" + w + ":" + h + ":flags=bilinear" : "") + ",format=nv12";
                    plans.Add(MakePlan(tag + e + " copy", key, device, down, EncoderArgs(e, kbps, fps), e));
                }
                if (cfg.Encoder != "gpu" || encs.Count == 0)
                {
                    string cpu = s + ",hwdownload,format=bgra" + (scale ? ",scale=" + w + ":" + h + ":flags=bilinear" : "") + ",format=yuv420p";
                    plans.Add(MakePlan(tag + "cpu", key, device, cpu, EncoderArgs("cpu", kbps, fps), "cpu"));
                }
                for (int i = first; i < plans.Count; i++) plans[i].Gfx = isGfx;
            }
            Detail = w + " x " + h + ", " + fps + " fps, " + (kbps / 1000.0).ToString("0.#", CultureInfo.InvariantCulture) + " Mbit/s";
            foreach (Plan pl in plans) { pl.Spot = spot; pl.Hwnd = hw; }
            return plans;
        }

        private static Plan MakePlan(string name, string key, string device, string chain, string enc, string encoder)
        {
            Plan p = new Plan();
            p.Name = name;
            p.Key = key;
            p.Encoder = encoder;
            p.Args = device + "|" + chain + "|" + enc;
            return p;
        }

        private static string Codec(string vendor)
        {
            return vendor == "nvidia" ? "h264_nvenc" : vendor == "amd" ? "h264_amf" : "h264_qsv";
        }

        private static string EncoderArgs(string e, int kbps, int fps)
        {
            string rate = " -b:v " + kbps + "k -maxrate " + kbps + "k -bufsize " + (kbps * 2) + "k -g " + fps + " -bf 0";
            switch (e)
            {
                case "nvidia": return "-c:v h264_nvenc -preset p3 -tune ll -rc cbr -no-scenecut 1 -forced-idr 1" + rate;
                case "amd": return "-c:v h264_amf -usage lowlatency -quality speed -rc cbr" + rate;
                case "intel": return "-c:v h264_qsv -preset veryfast -look_ahead 0" + rate;
                case "windows": return "-c:v h264_mf -hw_encoding 1 -rate_control cbr -scenario display_remoting" + rate;
                default: return Ffmpeg.HasEncoder("libx264") ? "-c:v libx264 -preset ultrafast -tune zerolatency -sc_threshold 0 -keyint_min " + fps + rate : "-c:v libopenh264 -allow_skip_frames 1" + rate;
            }
        }

        private int RunOnce(Settings cfg, Plan plan, int gen, out bool produced)
        {
            produced = false;
            lock (errLines) errLines.Clear();
            string[] parts = plan.Args.Split('|');
            StringBuilder a = new StringBuilder();
            a.Append("-hide_banner -loglevel warning -nostats ").Append(parts[0]);
            int inputs = 0;
            List<string> audioMaps = new List<string>();
            string mix = null;
            if (cfg.SystemAudio)
            {
                sysAudio = new AudioSource("system", AudioDevices.Render, cfg.SystemDevice, cfg.SystemGain / 100f);
                sysAudio.SetGains(cfg.AppGains);
                a.Append("-f f32le -ar 48000 -ac 2 -i \"").Append(sysAudio.PipePath).Append("\" ");
                inputs++;
            }
            if (cfg.Mic)
            {
                micAudio = new AudioSource("mic", AudioDevices.Capture, cfg.MicDevice, cfg.MicGain / 100f);
                a.Append("-f f32le -ar 48000 -ac 2 -i \"").Append(micAudio.PipePath).Append("\" ");
                inputs++;
            }
            string graph = parts[1] + "[v]";
            if (inputs == 2 && !cfg.SeparateTracks)
            {
                mix = "[0:a][1:a]amix=inputs=2:duration=longest:normalize=0[a]";
                graph += ";" + mix;
                audioMaps.Add("[a]");
            }
            else for (int i = 0; i < inputs; i++) audioMaps.Add(i + ":a");
            a.Append("-filter_complex \"").Append(graph).Append("\" -map \"[v]\" ");
            foreach (string m in audioMaps) a.Append("-map \"").Append(m).Append("\" ");
            a.Append(parts[2]).Append(' ');
            if (inputs > 0) a.Append("-c:a aac -b:a 160k ");
            if (inputs == 2 && cfg.SeparateTracks) a.Append("-metadata:s:a:0 title=System -metadata:s:a:1 title=Microphone ");
            a.Append("-f mpegts -muxdelay 0 -muxpreload 0 -flush_packets 1 pipe:1");

            string exe = Ffmpeg.Exe;
            if (exe == null) { SetState(RecState.NoFfmpeg, null); return -1; }
            ProcessStartInfo psi = new ProcessStartInfo(exe, a.ToString());
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.RedirectStandardInput = true;
            Process p = new Process();
            p.StartInfo = psi;
            p.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
            {
                if (string.IsNullOrEmpty(e.Data)) return;
                lock (errLines)
                {
                    errLines.AddLast(e.Data);
                    while (errLines.Count > 8) errLines.RemoveFirst();
                }
                FfLog(e.Data);
            };
            FfLog("---- " + plan.Name + ": ffmpeg " + a);
            try { p.Start(); }
            catch (System.ComponentModel.Win32Exception ex)
            {
                Log.Error("FFmpeg could not start: " + ex.Message);
                KillProcess();
                return ex.NativeErrorCode == 4551 || ex.NativeErrorCode == 1260 ? -4 : -3;
            }
            proc = p;
            try { p.PriorityClass = ProcessPriorityClass.AboveNormal; } catch { }
            p.BeginErrorReadLine();
            AudioSource sa = sysAudio, ma = micAudio;
            if (sa != null) sa.Start();
            if (ma != null) ma.Start();
            Process watched = p;
            System.Threading.Timer guard = new System.Threading.Timer(delegate
            {
                if (current != null || stopping || gen != generation) return;
                Log.Warn("Capture mode " + plan.Name + " gave no picture after 20 s, trying again");
                try { if (!watched.HasExited) watched.Kill(); } catch { }
            }, null, 20000, System.Threading.Timeout.Infinite);
            lock (gate)
            {
                session++;
                current = null;
            }
            int mySession = session;
            EncoderName = plan.Encoder;
            Stream stdout = p.StandardOutput.BaseStream;
            byte[] buf = new byte[188 * 700];
            int have = 0;
            bool announced = false;
            try
            {
                while (!stopping && gen == generation)
                {
                    int n = stdout.Read(buf, have, buf.Length - have);
                    if (n <= 0) break;
                    lastData = Environment.TickCount;
                    have += n;
                    int used = Parse(buf, have, mySession);
                    if (used < have) Buffer.BlockCopy(buf, used, buf, 0, have - used);
                    have -= used;
                    if (!announced && current != null)
                    {
                        announced = true;
                        produced = true;
                        Log.Info("Recording with " + plan.Name + ", " + Detail);
                        SetState(RecState.Running, null);
                    }
                }
            }
            catch (Exception ex) { if (!stopping) Log.Warn("Read: " + ex.Message); }
            guard.Dispose();
            int code = -1;
            try
            {
                if (!p.WaitForExit(3000)) p.Kill();
                p.WaitForExit(2000);
                code = p.ExitCode;
            }
            catch { }
            if (proc == p) KillProcess();
            return code;
        }

        private static readonly object ffGate = new object();

        private static void FfLog(string line)
        {
            try
            {
                lock (ffGate)
                {
                    Directory.CreateDirectory(Program.LogsDir);
                    string path = Path.Combine(Program.LogsDir, "ffmpeg.log");
                    FileInfo fi = new FileInfo(path);
                    if (fi.Exists && fi.Length > 512 * 1024)
                    {
                        File.Copy(path, Path.Combine(Program.LogsDir, "ffmpeg.old.log"), true);
                        File.Delete(path);
                    }
                    File.AppendAllText(path, DateTime.Now.ToString("HH:mm:ss.fff") + " " + line + Environment.NewLine, Encoding.UTF8);
                }
            }
            catch { }
        }

        private int Parse(byte[] buf, int len, int mySession)
        {
            int i = 0;
            while (i + 188 <= len)
            {
                if (buf[i] != 0x47)
                {
                    i++;
                    continue;
                }
                int pid = ((buf[i + 1] & 0x1F) << 8) | buf[i + 2];
                bool start = (buf[i + 1] & 0x40) != 0;
                int afc = (buf[i + 3] >> 4) & 3;
                lock (gate)
                {
                    if ((pid == 0 || pid == PmtPid) && start)
                    {
                        byte[] pk = new byte[188];
                        Buffer.BlockCopy(buf, i, pk, 0, 188);
                        headers[pid == 0 ? mySession * 2 : mySession * 2 + 1] = pk;
                    }
                    else
                    {
                        bool key = pid == VideoPid && start && (afc & 2) != 0 && buf[i + 4] > 0 && (buf[i + 5] & 0x40) != 0;
                        if (key)
                        {
                            current = new Chunk();
                            current.Time = clock.ElapsedMilliseconds;
                            current.Session = mySession;
                            chunks.Add(current);
                            Prune();
                        }
                        if (current != null)
                        {
                            int before = current.Blocks.Count;
                            current.Append(buf, i, 188);
                            bytesHeld += (current.Blocks.Count - before) * (long)Chunk.BlockSize;
                        }
                        if (rec != null)
                        {
                            byte[] pat, pmt;
                            headers.TryGetValue(mySession * 2, out pat);
                            headers.TryGetValue(mySession * 2 + 1, out pmt);
                            rec.Packet(buf, i, key, mySession, pat, pmt);
                        }
                    }
                }
                i += 188;
            }
            return i;
        }

        public int KeepSeconds = 60;

        private void Prune()
        {
            long limit = clock.ElapsedMilliseconds - (KeepSeconds + 3) * 1000L;
            int remove = 0;
            while (remove < chunks.Count - 1 && chunks[remove + 1].Time <= limit) remove++;
            for (int k = 0; k < remove; k++) bytesHeld -= chunks[k].Blocks.Count * (long)Chunk.BlockSize;
            if (remove > 0) chunks.RemoveRange(0, remove);
            HashSet<int> live = new HashSet<int>();
            foreach (Chunk c in chunks) live.Add(c.Session);
            List<int> drop = new List<int>();
            foreach (int k in headers.Keys) if (!live.Contains(k / 2) && k / 2 != session) drop.Add(k);
            foreach (int k in drop) headers.Remove(k);
        }

        public ClipResult Save(int seconds, string folder, string format, string appName)
        {
            ClipResult r = new ClipResult();
            r.App = appName;
            Thread.Sleep(350);
            List<KeyValuePair<Chunk, int>> pick = new List<KeyValuePair<Chunk, int>>();
            Dictionary<int, byte[]> heads = new Dictionary<int, byte[]>();
            long now;
            lock (gate)
            {
                now = clock.ElapsedMilliseconds;
                long cut = now - seconds * 1000L;
                int first = 0;
                for (int i = 0; i < chunks.Count; i++) if (chunks[i].Time <= cut) first = i;
                for (int i = first; i < chunks.Count; i++) pick.Add(new KeyValuePair<Chunk, int>(chunks[i], chunks[i].Length));
                foreach (KeyValuePair<int, byte[]> h in headers) heads[h.Key] = h.Value;
            }
            if (pick.Count == 0 || (pick.Count == 1 && now - pick[0].Key.Time < 500))
            {
                r.Error = L.T("errNothing");
                return r;
            }
            r.Seconds = Math.Min(seconds, (now - pick[0].Key.Time) / 1000.0);
            string tmpDir = Path.Combine(Program.DataDir, "tmp");
            long need = 0;
            foreach (KeyValuePair<Chunk, int> kv in pick) need += kv.Value;
            need += 64L * 1024 * 1024;
            bool same = Space.SameDrive(tmpDir, folder);
            long tmpFree = Space.Free(Program.DataDir), outFree = Space.Free(folder);
            if (same ? (tmpFree >= 0 && tmpFree < need * 2) : (tmpFree >= 0 && tmpFree < need))
            {
                r.Error = Space.Message(Program.DataDir);
                Log.Warn("Clip not saved, low space on " + Space.Drive(Program.DataDir));
                return r;
            }
            if (!same && outFree >= 0 && outFree < need)
            {
                r.Error = Space.Message(folder);
                Log.Warn("Clip not saved, low space on " + Space.Drive(folder));
                return r;
            }
            Directory.CreateDirectory(tmpDir);
            List<string> parts = new List<string>();
            try
            {
                int sess = -1;
                FileStream fs = null;
                try
                {
                    foreach (KeyValuePair<Chunk, int> kv in pick)
                    {
                        if (kv.Key.Session != sess)
                        {
                            if (fs != null) fs.Dispose();
                            sess = kv.Key.Session;
                            string part = Path.Combine(tmpDir, "part" + parts.Count + "-" + DateTime.Now.Ticks + ".ts");
                            parts.Add(part);
                            fs = File.Create(part);
                            byte[] pat, pmt;
                            if (heads.TryGetValue(sess * 2, out pat)) fs.Write(pat, 0, 188);
                            if (heads.TryGetValue(sess * 2 + 1, out pmt)) fs.Write(pmt, 0, 188);
                        }
                        kv.Key.WriteTo(fs, kv.Value);
                    }
                }
                finally { if (fs != null) fs.Dispose(); }

                Directory.CreateDirectory(folder);
                string stamp = DateTime.Now.ToString("yyyy-MM-dd HH-mm-ss");
                string baseName = (string.IsNullOrEmpty(appName) ? "Clip" : appName) + " " + stamp;
                string path = Path.Combine(folder, baseName + "." + format);
                for (int n = 2; File.Exists(path); n++) path = Path.Combine(folder, baseName + " (" + n + ")." + format);
                string input;
                string list = null;
                if (parts.Count == 1) input = "-i \"" + parts[0] + "\"";
                else
                {
                    list = Path.Combine(tmpDir, "list-" + DateTime.Now.Ticks + ".txt");
                    StringBuilder sb = new StringBuilder();
                    foreach (string part in parts) sb.Append("file '").Append(part.Replace("'", "'\\''")).Append("'\n");
                    File.WriteAllText(list, sb.ToString());
                    input = "-f concat -safe 0 -i \"" + list + "\"";
                }
                string args = "-y -hide_banner -loglevel error " + input + " -map 0 -c copy -avoid_negative_ts make_zero " +
                              (format == "mp4" ? "-movflags +faststart " : "") + "\"" + path + "\"";
                StringBuilder err = new StringBuilder();
                int code = Ffmpeg.RunCode(Ffmpeg.Exe, args, 120000, err);
                if (list != null) try { File.Delete(list); } catch { }
                if (code != 0 || !File.Exists(path))
                {
                    Log.Error("Save failed (" + code + "): " + err.ToString().Trim());
                    try { if (File.Exists(path)) File.Delete(path); } catch { }
                    string e = err.ToString();
                    r.Error = e.IndexOf("No space left", StringComparison.OrdinalIgnoreCase) >= 0 || e.IndexOf("not enough space", StringComparison.OrdinalIgnoreCase) >= 0 ? Space.Message(folder) : L.T("errSave");
                    return r;
                }
                r.Path = path;
                r.Bytes = new FileInfo(path).Length;
                Log.Info("Saved " + path + " (" + r.Seconds.ToString("0.0", CultureInfo.InvariantCulture) + " s, " + r.Bytes / 1024 + " KB)");
                Thumbs.Make(path);
                return r;
            }
            catch (Exception ex)
            {
                Log.Error("Save: " + ex);
                r.Error = Space.IsFull(ex) ? Space.Message(Program.DataDir) : ex.Message;
                return r;
            }
            finally
            {
                foreach (string part in parts) try { File.Delete(part); } catch { }
            }
        }

        public void Dispose() { Stop(true); }
    }

    internal static class Thumbs
    {
        public static string Dir { get { return Path.Combine(Program.DataDir, "thumbs"); } }

        public static string For(string clip)
        {
            return Path.Combine(Dir, Path.GetFileName(clip) + ".jpg");
        }

        public static void Make(string clip)
        {
            try
            {
                Directory.CreateDirectory(Dir);
                string exe = Ffmpeg.Exe;
                if (exe == null) return;
                Ffmpeg.RunCode(exe, "-y -hide_banner -loglevel error -ss 0.5 -i \"" + clip + "\" -frames:v 1 -vf scale=256:-2 -q:v 4 \"" + For(clip) + "\"", 20000, null);
            }
            catch (Exception ex) { Log.Warn("Thumbnail: " + ex.Message); }
        }

        public static void Clean(IEnumerable<string> keep)
        {
            try
            {
                if (!Directory.Exists(Dir)) return;
                HashSet<string> k = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (string c in keep) k.Add(Path.GetFileName(For(c)));
                foreach (string f in Directory.GetFiles(Dir, "*.jpg"))
                    if (!k.Contains(Path.GetFileName(f))) File.Delete(f);
            }
            catch { }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text;

namespace Hindreel
{
    internal sealed class Recording
    {
        public readonly string Folder, Format, App, Dir;
        public readonly DateTime Started = DateTime.Now;
        public readonly List<string> Parts = new List<string>();
        private readonly Stopwatch active = new Stopwatch();
        private FileStream fs;
        private int session = -1;
        private bool paused;
        public long Bytes;
        public string Error;

        public Recording(string folder, string format, string app)
        {
            Folder = folder;
            Format = format;
            App = app;
            Dir = Path.Combine(folder, ".hindreel-recording-" + DateTime.Now.Ticks);
            Directory.CreateDirectory(Dir);
            try { File.SetAttributes(Dir, File.GetAttributes(Dir) | FileAttributes.Hidden); } catch { }
            File.WriteAllText(Path.Combine(Dir, "info.txt"), format + "\n" + (app ?? ""), Encoding.UTF8);
            active.Start();
        }

        public bool Paused { get { return paused; } }
        public double Seconds { get { return active.Elapsed.TotalSeconds; } }

        public void SetPaused(bool on)
        {
            if (on == paused) return;
            paused = on;
            if (on) { active.Stop(); Close(); }
            else active.Start();
        }

        public void Packet(byte[] buf, int offset, bool key, int sess, byte[] pat, byte[] pmt)
        {
            if (paused || Error != null) return;
            try
            {
                if (fs == null || sess != session)
                {
                    if (!key) return;
                    Close();
                    session = sess;
                    string part = Path.Combine(Dir, "part" + Parts.Count.ToString("000", CultureInfo.InvariantCulture) + ".ts");
                    Parts.Add(part);
                    fs = new FileStream(part, FileMode.Create, FileAccess.Write, FileShare.Read, 1 << 20);
                    if (pat != null) { fs.Write(pat, 0, 188); Bytes += 188; }
                    if (pmt != null) { fs.Write(pmt, 0, 188); Bytes += 188; }
                }
                fs.Write(buf, offset, 188);
                Bytes += 188;
            }
            catch (Exception ex)
            {
                Error = Space.IsFull(ex) ? Space.Message(Folder) : ex.Message;
                Log.Error("Recording write: " + ex.Message);
                Close();
            }
        }

        public void Close()
        {
            if (fs == null) return;
            try { fs.Dispose(); } catch { }
            fs = null;
        }

        public ClipResult Finish()
        {
            active.Stop();
            Close();
            return Join(Dir, Folder, Format, App, Seconds);
        }

        public static ClipResult Join(string dir, string folder, string format, string app, double seconds)
        {
            ClipResult r = new ClipResult();
            r.App = app;
            List<string> parts = new List<string>();
            foreach (string f in Directory.GetFiles(dir, "part*.ts"))
                if (new FileInfo(f).Length > 188 * 4) parts.Add(f);
            parts.Sort(StringComparer.OrdinalIgnoreCase);
            if (parts.Count == 0)
            {
                r.Error = L.T("errNothing");
                TryDelete(dir);
                return r;
            }
            string stamp = Directory.GetCreationTime(dir).ToString("yyyy-MM-dd HH-mm-ss");
            string baseName = (string.IsNullOrEmpty(app) ? L.T("recordingName") : app) + " " + stamp;
            string path = Path.Combine(folder, baseName + "." + format);
            for (int n = 2; File.Exists(path); n++) path = Path.Combine(folder, baseName + " (" + n + ")." + format);
            long size = 0;
            foreach (string f in parts) size += new FileInfo(f).Length;
            long free = Space.Free(folder);
            if (free >= 0 && free < size + Space.Margin)
            {
                Log.Warn("Not enough space to join the recording (" + size / 1048576 + " MB needed, " + free / 1048576 + " MB free), keeping the parts");
                r.Error = KeepParts(parts, folder, baseName);
                TryDelete(dir);
                return r;
            }
            string list = Path.Combine(dir, "list.txt");
            StringBuilder sb = new StringBuilder();
            foreach (string part in parts) sb.Append("file '").Append(part.Replace("'", "'\\''")).Append("'\n");
            File.WriteAllText(list, sb.ToString());
            string args = "-y -hide_banner -loglevel error -f concat -safe 0 -i \"" + list + "\" -map 0 -c copy -avoid_negative_ts make_zero " +
                          (format == "mp4" ? "-movflags +faststart " : "") + "\"" + path + "\"";
            StringBuilder err = new StringBuilder();
            int code = Ffmpeg.Exe == null ? -1 : Ffmpeg.RunCode(Ffmpeg.Exe, args, 30 * 60 * 1000, err);
            if (code != 0 || !File.Exists(path))
            {
                Log.Error("Recording join failed (" + code + "): " + err.ToString().Trim());
                try { if (File.Exists(path)) File.Delete(path); } catch { }
                r.Error = KeepParts(parts, folder, baseName);
                TryDelete(dir);
                return r;
            }
            TryDelete(dir);
            r.Path = path;
            r.Seconds = seconds > 0 ? seconds : Probe(path);
            r.Bytes = new FileInfo(path).Length;
            Log.Info("Recording saved " + path + " (" + r.Seconds.ToString("0.0", CultureInfo.InvariantCulture) + " s, " + r.Bytes / 1024 + " KB)");
            Thumbs.Make(path);
            return r;
        }

        private static double Probe(string path)
        {
            try
            {
                StringBuilder err = new StringBuilder();
                Ffmpeg.RunCode(Ffmpeg.Exe, "-hide_banner -i \"" + path + "\"", 20000, err);
                string s = err.ToString();
                int i = s.IndexOf("Duration: ", StringComparison.Ordinal);
                if (i >= 0)
                {
                    TimeSpan t;
                    if (TimeSpan.TryParse(s.Substring(i + 10, 11), CultureInfo.InvariantCulture, out t)) return t.TotalSeconds;
                }
            }
            catch { }
            return 0;
        }

        private static string KeepParts(List<string> parts, string folder, string baseName)
        {
            int kept = 0;
            for (int i = 0; i < parts.Count; i++)
            {
                try
                {
                    string target = Path.Combine(folder, baseName + (parts.Count > 1 ? " part " + (i + 1) : "") + ".ts");
                    File.Move(parts[i], target);
                    kept++;
                }
                catch (Exception ex) { Log.Warn("Keep part: " + ex.Message); }
            }
            return kept > 0 ? L.T("errJoinKept") : L.T("errSave");
        }

        private static void TryDelete(string dir)
        {
            try { Directory.Delete(dir, true); } catch (Exception ex) { Log.Warn("Recording folder: " + ex.Message); }
        }

        public static List<string> Leftovers(string folder)
        {
            List<string> list = new List<string>();
            try
            {
                if (Directory.Exists(folder))
                    foreach (string d in Directory.GetDirectories(folder, ".hindreel-recording-*")) list.Add(d);
            }
            catch { }
            return list;
        }

        public static ClipResult Recover(string dir, string folder)
        {
            string format = "mp4", app = null;
            try
            {
                string[] info = File.ReadAllLines(Path.Combine(dir, "info.txt"), Encoding.UTF8);
                if (info.Length > 0 && (info[0] == "mp4" || info[0] == "mkv")) format = info[0];
                if (info.Length > 1 && info[1].Length > 0) app = info[1];
            }
            catch { }
            Log.Info("Recovering an unfinished recording from " + dir);
            return Join(dir, folder, format, app, 0);
        }
    }

    internal static class Space
    {
        public const long Margin = 300L * 1024 * 1024;
        public const long StartNeeds = 2L * 1024 * 1024 * 1024;

        public static long Free(string path)
        {
            try
            {
                string root = Path.GetPathRoot(Path.GetFullPath(path));
                if (string.IsNullOrEmpty(root)) return -1;
                if (root.StartsWith(@"\\", StringComparison.Ordinal))
                {
                    ulong a, t, f;
                    string dir = path;
                    while (!Directory.Exists(dir) && Path.GetDirectoryName(dir) != null) dir = Path.GetDirectoryName(dir);
                    return Native.GetDiskFreeSpaceEx(dir, out a, out t, out f) ? (long)a : -1;
                }
                return new DriveInfo(root).AvailableFreeSpace;
            }
            catch { return -1; }
        }

        public static string Drive(string path)
        {
            try
            {
                string root = Path.GetPathRoot(Path.GetFullPath(path)) ?? "";
                return root.TrimEnd('\\');
            }
            catch { return ""; }
        }

        public static bool SameDrive(string a, string b)
        {
            return string.Equals(Drive(a), Drive(b), StringComparison.OrdinalIgnoreCase);
        }

        public static bool IsFull(Exception ex)
        {
            IOException io = ex as IOException;
            if (io == null) return false;
            int code = io.HResult & 0xFFFF;
            return code == 0x70 || code == 0x27;
        }

        public static string Message(string path)
        {
            long free = Free(path);
            return L.F("errSpace", Drive(path), L.Size(Math.Max(0, free)));
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Hindreel
{
    internal sealed class ScreenInfo
    {
        public int Adapter, Output;
        public string Device;
        public string AdapterName;
        public int VendorId;
        public RECT Bounds;
        public bool Primary;

        public int Width { get { return Bounds.Width; } }
        public int Height { get { return Bounds.Height; } }
    }

    internal static class Screens
    {
        [DllImport("dxgi.dll")] private static extern int CreateDXGIFactory1(ref Guid iid, out IntPtr factory);

        [UnmanagedFunctionPointer(CallingConvention.StdCall)] private delegate int EnumFn(IntPtr self, uint index, out IntPtr result);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)] private delegate int DescFn(IntPtr self, IntPtr desc);

        private static T Slot<T>(IntPtr obj, int index) where T : class
        {
            IntPtr vtable = Marshal.ReadIntPtr(obj);
            IntPtr fn = Marshal.ReadIntPtr(vtable, index * IntPtr.Size);
            return Marshal.GetDelegateForFunctionPointer(fn, typeof(T)) as T;
        }

        public static List<ScreenInfo> List()
        {
            List<ScreenInfo> list = new List<ScreenInfo>();
            IntPtr factory = IntPtr.Zero;
            try
            {
                Guid iid = new Guid("770AAE78-F26F-4DBA-A829-253C83D1B387");
                if (CreateDXGIFactory1(ref iid, out factory) != 0) return list;
                EnumFn enumAdapters = Slot<EnumFn>(factory, 12);
                for (uint a = 0; a < 16; a++)
                {
                    IntPtr adapter;
                    if (enumAdapters(factory, a, out adapter) != 0) break;
                    try
                    {
                        IntPtr ad = Marshal.AllocHGlobal(512);
                        string adapterName = "";
                        int vendor = 0;
                        try
                        {
                            if (Slot<DescFn>(adapter, 8)(adapter, ad) == 0)
                            {
                                adapterName = Marshal.PtrToStringUni(ad, 128).TrimEnd('\0');
                                vendor = Marshal.ReadInt32(ad, 256);
                            }
                        }
                        finally { Marshal.FreeHGlobal(ad); }
                        EnumFn enumOutputs = Slot<EnumFn>(adapter, 7);
                        for (uint o = 0; o < 16; o++)
                        {
                            IntPtr output;
                            if (enumOutputs(adapter, o, out output) != 0) break;
                            IntPtr od = Marshal.AllocHGlobal(256);
                            try
                            {
                                if (Slot<DescFn>(output, 7)(output, od) != 0) continue;
                                ScreenInfo s = new ScreenInfo();
                                s.Adapter = (int)a;
                                s.Output = (int)o;
                                s.Device = Marshal.PtrToStringUni(od, 32).TrimEnd('\0');
                                s.Bounds.Left = Marshal.ReadInt32(od, 64);
                                s.Bounds.Top = Marshal.ReadInt32(od, 68);
                                s.Bounds.Right = Marshal.ReadInt32(od, 72);
                                s.Bounds.Bottom = Marshal.ReadInt32(od, 76);
                                bool attached = Marshal.ReadInt32(od, 80) != 0;
                                s.AdapterName = adapterName;
                                s.VendorId = vendor;
                                s.Primary = s.Bounds.Left == 0 && s.Bounds.Top == 0;
                                if (attached) list.Add(s);
                            }
                            finally
                            {
                                Marshal.FreeHGlobal(od);
                                Marshal.Release(output);
                            }
                        }
                    }
                    finally { Marshal.Release(adapter); }
                }
            }
            catch (Exception ex) { Log.Warn("Screens: " + ex.Message); }
            finally { if (factory != IntPtr.Zero) Marshal.Release(factory); }
            list.Sort(delegate(ScreenInfo x, ScreenInfo y)
            {
                if (x.Primary != y.Primary) return x.Primary ? -1 : 1;
                int c = x.Bounds.Left.CompareTo(y.Bounds.Left);
                return c != 0 ? c : x.Bounds.Top.CompareTo(y.Bounds.Top);
            });
            return list;
        }

        public static ScreenInfo Find(List<ScreenInfo> list, string device)
        {
            if (list.Count == 0) return null;
            if (!string.IsNullOrEmpty(device))
                foreach (ScreenInfo s in list) if (string.Equals(s.Device, device, StringComparison.OrdinalIgnoreCase)) return s;
            return list[0];
        }

        public static string Label(ScreenInfo s, int index)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append(L.F("screenN", index + 1)).Append("  ").Append(s.Width).Append(" x ").Append(s.Height);
            if (s.Primary) sb.Append("  ").Append(L.T("screenMain"));
            return sb.ToString();
        }

        public static string Vendor(int id)
        {
            switch (id)
            {
                case 0x10DE: return "nvidia";
                case 0x1002: case 0x1022: return "amd";
                case 0x8086: return "intel";
                default: return "";
            }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace Hindreel
{
    internal sealed class Shortcut
    {
        public int Seconds = 30;
        public string Kind = "clip";
        public HotkeySpec Keys = new HotkeySpec();

        public bool IsClip { get { return Kind == "clip"; } }
        public int Order { get { return Kind == "clip" ? Seconds : Kind == "record" ? 100000 : 100001; } }

        public static Shortcut Action(string kind, string keys)
        {
            Shortcut s = Make(30, keys);
            s.Kind = kind;
            return s;
        }
        public bool On = true;
        public bool Taken;

        public Shortcut Clone()
        {
            Shortcut s = (Shortcut)MemberwiseClone();
            s.Keys = Keys.Clone();
            return s;
        }

        public static Shortcut Make(int seconds, string keys)
        {
            Shortcut s = new Shortcut();
            s.Seconds = seconds;
            s.Keys = HotkeySpec.Parse(keys);
            return s;
        }
    }

    internal sealed class Settings
    {
        public const int MaxSeconds = 600;
        public List<Shortcut> Shortcuts = new List<Shortcut>();
        public string Screen = "";
        public string CaptureMode = "screen";
        public string WindowExe = "";
        public string WindowName = "";
        public int Fps = 60;
        public string Quality = "medium";
        public string Resolution = "native";
        public string Encoder = "auto";
        public bool Cursor = true;
        public bool SystemAudio = true;
        public string SystemDevice = "";
        public bool Mic = true;
        public string MicDevice = "";
        public int MicGain = 100;
        public int SystemGain = 100;
        public bool SeparateTracks;
        public List<AppVolume> AppVolumes = new List<AppVolume>();
        public string Folder = "";
        public string Format = "mp4";
        public bool NameAfterApp = true;
        public bool Sound;
        public bool Countdown;
        public bool Message = true;
        public bool StartWithWindows;
        public bool Paused;
        public string FfmpegPath = "";
        public string Language = "en";
        public string Theme = "system";

        private static string FilePath { get { return Path.Combine(Program.DataDir, "settings.json"); } }

        public static string DefaultFolder
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyVideos), "Hindreel"); }
        }

        public AppVolume FindVolume(string exe)
        {
            string k = AppAudio.Key(exe);
            foreach (AppVolume v in AppVolumes) if (AppAudio.Key(v.Exe) == k) return v;
            return null;
        }

        public Dictionary<string, float> AppGains
        {
            get
            {
                Dictionary<string, float> d = new Dictionary<string, float>();
                foreach (AppVolume v in AppVolumes)
                {
                    float g = v.Muted ? 0f : v.Volume / 100f;
                    if (g != 1f) d[AppAudio.Key(v.Exe)] = g;
                }
                return d;
            }
        }

        public bool WindowMode { get { return CaptureMode == "window"; } }

        public string ClipFolder { get { return string.IsNullOrEmpty(Folder) ? DefaultFolder : Folder; } }

        public int BufferSeconds
        {
            get
            {
                int max = 0;
                foreach (Shortcut s in Shortcuts) if (s.On && s.IsClip && s.Seconds > max) max = s.Seconds;
                return Math.Max(5, Math.Min(MaxSeconds, max));
            }
        }

        public static List<Shortcut> Defaults()
        {
            List<Shortcut> list = new List<Shortcut>();
            list.Add(Shortcut.Make(15, "Ctrl+Alt+F6"));
            list.Add(Shortcut.Make(30, "Ctrl+Alt+F7"));
            list.Add(Shortcut.Action("record", "Ctrl+Alt+F9"));
            list.Add(Shortcut.Action("pause", "Ctrl+Alt+F10"));
            return list;
        }

        public static Settings Load()
        {
            Settings s = new Settings();
            if (CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "fr") s.Language = "fr";
            bool loaded = false;
            try
            {
                if (File.Exists(FilePath))
                {
                    JObj o = Json.Parse(File.ReadAllText(FilePath, Encoding.UTF8));
                    if (o != null)
                    {
                        loaded = true;
                        List<object> list = o.ContainsKey("shortcuts") ? o["shortcuts"] as List<object> : null;
                        if (list == null) s.Shortcuts = Defaults();
                        else
                            foreach (object item in list)
                            {
                                JObj j = item as JObj;
                                if (j == null) continue;
                                Shortcut sc = new Shortcut();
                                sc.Seconds = Math.Max(1, Math.Min(MaxSeconds, j.Int("seconds", 30)));
                                sc.Keys = HotkeySpec.Parse(j.Str("keys"));
                                sc.On = j.Bool("on", true);
                                sc.Kind = Pick(j.Str("kind"), "clip", "clip", "record", "pause");
                                s.Shortcuts.Add(sc);
                            }
                        if (list != null && !o.Bool("recordKeys", false))
                        {
                            HashSet<string> used = new HashSet<string>();
                            foreach (Shortcut x in s.Shortcuts) used.Add(x.Keys.Serialize());
                            foreach (Shortcut x in Defaults())
                                if (!x.IsClip && !used.Contains(x.Keys.Serialize())) s.Shortcuts.Add(x);
                        }
                        s.Screen = o.Str("screen") ?? "";
                        s.CaptureMode = Pick(o.Str("captureMode"), s.CaptureMode, "screen", "window");
                        s.WindowExe = o.Str("windowExe") ?? "";
                        s.WindowName = o.Str("windowName") ?? s.WindowExe;
                        s.Fps = o.Int("fps", 60) == 30 ? 30 : 60;
                        s.Quality = Pick(o.Str("quality"), s.Quality, "low", "medium", "high", "max");
                        s.Resolution = Pick(o.Str("resolution"), s.Resolution, "native", "1080", "720");
                        s.Encoder = Pick(o.Str("encoder"), s.Encoder, "auto", "gpu", "cpu");
                        s.Cursor = o.Bool("cursor", s.Cursor);
                        s.SystemAudio = o.Bool("systemAudio", s.SystemAudio);
                        s.SystemDevice = o.Str("systemDevice") ?? "";
                        s.Mic = o.Bool("mic", s.Mic);
                        s.MicDevice = o.Str("micDevice") ?? "";
                        s.MicGain = Math.Max(0, Math.Min(300, o.Int("micGain", 100)));
                        s.SystemGain = Math.Max(0, Math.Min(200, o.Int("systemGain", 100)));
                        s.SeparateTracks = o.Bool("separateTracks", s.SeparateTracks);
                        foreach (string list2 in new[] { "appVolumes", "mutedApps" })
                        {
                            List<object> vols = o.ContainsKey(list2) ? o[list2] as List<object> : null;
                            if (vols == null) continue;
                            foreach (object item in vols)
                            {
                                JObj j = item as JObj;
                                if (j == null || string.IsNullOrEmpty(j.Str("exe"))) continue;
                                AppVolume v = new AppVolume();
                                v.Exe = j.Str("exe");
                                v.Name = j.Str("name") ?? v.Exe;
                                v.Volume = Math.Max(0, Math.Min(200, j.Int("volume", 100)));
                                v.Muted = list2 == "mutedApps" || j.Bool("muted", false);
                                if (s.FindVolume(v.Exe) == null) s.AppVolumes.Add(v);
                            }
                        }
                        s.Folder = o.Str("folder") ?? "";
                        s.Format = Pick(o.Str("format"), s.Format, "mp4", "mkv");
                        s.NameAfterApp = o.Bool("nameAfterApp", s.NameAfterApp);
                        s.Sound = o.Bool("sound", s.Sound);
                        s.Countdown = o.Bool("countdown", s.Countdown);
                        s.Message = o.Bool("message", s.Message);
                        s.StartWithWindows = o.Bool("startup", s.StartWithWindows);
                        s.Paused = o.Bool("paused", s.Paused);
                        s.FfmpegPath = o.Str("ffmpeg") ?? "";
                        s.Language = o.Str("language") == "fr" ? "fr" : o.Str("language") == "en" ? "en" : s.Language;
                        s.Theme = Pick(o.Str("theme"), s.Theme, "light", "dark", "system");
                    }
                }
            }
            catch (Exception ex) { Log.Error("Could not read settings: " + ex.Message); }
            if (!loaded) s.Shortcuts = Defaults();
            return s;
        }

        private static string Pick(string v, string fallback, params string[] allowed)
        {
            if (v == null) return fallback;
            foreach (string a in allowed) if (a == v) return v;
            return fallback;
        }

        public void Save()
        {
            try
            {
                Directory.CreateDirectory(Program.DataDir);
                JObj o = new JObj();
                List<object> list = new List<object>();
                foreach (Shortcut sc in Shortcuts)
                    list.Add(new JObj().Put("seconds", sc.Seconds).Put("kind", sc.Kind).Put("keys", sc.Keys.Serialize()).Put("on", sc.On));
                o["shortcuts"] = list;
                o["recordKeys"] = true;
                List<object> vols = new List<object>();
                foreach (AppVolume v in AppVolumes)
                    if (v.Muted || v.Volume != 100) vols.Add(new JObj().Put("exe", v.Exe).Put("name", v.Name).Put("volume", v.Volume).Put("muted", v.Muted));
                o["appVolumes"] = vols;
                o.Put("captureMode", CaptureMode).Put("windowExe", WindowExe).Put("windowName", WindowName);
                o.Put("screen", Screen).Put("fps", Fps).Put("quality", Quality).Put("resolution", Resolution).Put("encoder", Encoder).Put("cursor", Cursor);
                o.Put("systemAudio", SystemAudio).Put("systemDevice", SystemDevice).Put("mic", Mic).Put("micDevice", MicDevice).Put("micGain", MicGain).Put("systemGain", SystemGain).Put("separateTracks", SeparateTracks);
                o.Put("folder", Folder).Put("format", Format).Put("nameAfterApp", NameAfterApp).Put("sound", Sound).Put("countdown", Countdown).Put("message", Message);
                o.Put("startup", StartWithWindows).Put("paused", Paused).Put("ffmpeg", FfmpegPath).Put("language", Language).Put("theme", Theme);
                string tmp = FilePath + ".tmp";
                File.WriteAllText(tmp, Json.Write(o), new UTF8Encoding(false));
                if (File.Exists(FilePath)) File.Delete(FilePath);
                File.Move(tmp, FilePath);
            }
            catch (Exception ex) { Log.Error("Could not save settings: " + ex.Message); }
        }
    }

    internal sealed class AppVolume
    {
        public string Exe;
        public string Name;
        public int Volume = 100;
        public bool Muted;
    }

    internal static class Log
    {
        private static readonly object gate = new object();

        public static void Info(string message) { Write("INFO", message); }
        public static void Warn(string message) { Write("WARN", message); }
        public static void Error(string message) { Write("ERROR", message); }

        private static void Write(string level, string message)
        {
            try
            {
                lock (gate)
                {
                    Directory.CreateDirectory(Program.LogsDir);
                    string path = Path.Combine(Program.LogsDir, "Hindreel.log");
                    FileInfo fi = new FileInfo(path);
                    if (fi.Exists && fi.Length > 1024 * 1024)
                    {
                        File.Copy(path, Path.Combine(Program.LogsDir, "Hindreel.old.log"), true);
                        File.Delete(path);
                    }
                    File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff") + " " + level + " " + message + Environment.NewLine, Encoding.UTF8);
                }
            }
            catch { }
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Text;
using Microsoft.Win32;

namespace Hindreel
{
    internal sealed class Palette
    {
        public bool Dark;
        public Color Bg, Surface, Surface2, Border, Track, HoverFill, Text, Muted, Faint;
        public Color Orange, OrangeHover, OrangeSoft, OnOrange, Danger;
    }

    internal static class Theme
    {
        public static Palette P = Make(false);

        private static Color C(int rgb) { return Color.FromArgb(255, (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255); }

        public static readonly Color Charcoal = C(0x20252B);
        public static readonly Color Orange = C(0xF28C28);
        public static readonly Color OffWhite = C(0xF5F3EF);
        public static readonly Color Grey = C(0x9AA0A6);

        public static Palette Make(bool dark)
        {
            Palette p = new Palette();
            p.Dark = dark;
            p.Orange = Orange;
            p.OnOrange = Charcoal;
            if (!dark)
            {
                p.Bg = C(0xF5F3EF); p.Surface = C(0xFFFFFF); p.Surface2 = C(0xFAF9F7); p.Border = C(0xE5E7EB);
                p.Track = C(0xD3D6DB); p.HoverFill = C(0xEAE7E1);
                p.Text = C(0x20252B); p.Muted = C(0x5E656D); p.Faint = C(0x9AA0A6);
                p.OrangeHover = C(0xE07B18); p.OrangeSoft = C(0xFDEEDD); p.Danger = C(0xD64545);
            }
            else
            {
                p.Bg = C(0x16191D); p.Surface = C(0x20252B); p.Surface2 = C(0x2A3038); p.Border = C(0x343B44);
                p.Track = C(0x434B55); p.HoverFill = C(0x2A3038);
                p.Text = C(0xF5F3EF); p.Muted = C(0xA3AAB1); p.Faint = C(0x6F767E);
                p.OrangeHover = C(0xF59D47); p.OrangeSoft = C(0x3A2F26); p.Danger = C(0xE36A6A);
            }
            return p;
        }

        public static void Apply(string mode)
        {
            bool dark = mode == "dark" || (mode == "system" && SystemIsDark());
            P = Make(dark);
        }

        public static bool SystemIsDark()
        {
            try
            {
                using (RegistryKey k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                {
                    object v = k == null ? null : k.GetValue("AppsUseLightTheme");
                    return v is int && (int)v == 0;
                }
            }
            catch { return false; }
        }
    }

    internal static class Fonts
    {
        private static readonly Dictionary<string, Font> cache = new Dictionary<string, Font>();
        private static readonly PrivateFontCollection pfc = new PrivateFontCollection();
        private static readonly Dictionary<string, FontFamily> families = new Dictionary<string, FontFamily>(StringComparer.OrdinalIgnoreCase);
        private static string head = "Segoe UI Semibold", body = "Segoe UI", strong = "Segoe UI Semibold";
        private static bool loaded;

        [System.Runtime.InteropServices.DllImport("gdi32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
        private static extern int AddFontResourceEx(string file, uint flags, IntPtr reserved);

        public static void Load(string dir)
        {
            if (loaded) return;
            loaded = true;
            foreach (string f in new[] { "Poppins-SemiBold.ttf", "Inter-Regular.ttf", "Inter-SemiBold.ttf" })
            {
                string path = System.IO.Path.Combine(dir, f);
                if (!System.IO.File.Exists(path)) continue;
                try
                {
                    AddFontResourceEx(path, 0x10, IntPtr.Zero);
                    pfc.AddFontFile(path);
                }
                catch { }
            }
            foreach (FontFamily fam in pfc.Families) families[fam.Name] = fam;
            if (families.ContainsKey("SD Poppins SemiBold")) head = "SD Poppins SemiBold";
            if (families.ContainsKey("SD Inter")) body = "SD Inter";
            if (families.ContainsKey("SD Inter SemiBold")) strong = "SD Inter SemiBold";
        }

        public static Font Head(float px) { return Get(head, px); }
        public static Font Body(float px) { return Get(body, px); }
        public static Font Strong(float px) { return Get(strong, px); }

        private static Font Get(string family, float px)
        {
            if (!loaded && Program.AppDir != null) Load(System.IO.Path.Combine(Program.AssetsDir, "fonts"));
            px = (float)Math.Round(px, 1);
            string key = family + "|" + px;
            Font f;
            lock (cache)
            {
                if (!cache.TryGetValue(key, out f))
                {
                    FontFamily fam;
                    f = families.TryGetValue(family, out fam) ? new Font(fam, px, FontStyle.Regular, GraphicsUnit.Pixel) : new Font(family, px, FontStyle.Regular, GraphicsUnit.Pixel);
                    cache[key] = f;
                }
            }
            return f;
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Hindreel
{
    internal sealed class ClipFile
    {
        public string Path;
        public DateTime Time;
        public long Bytes;
    }

    internal sealed class TrayApp : ApplicationContext
    {
        public readonly Settings Cfg;
        public readonly Recorder Rec = new Recorder();
        public RecState FakeState = RecState.Running;
        private readonly bool preview;
        private readonly Control invoker;
        private NotifyIcon tray;
        private ContextMenuStrip menu;
        private Icon trayIcon;
        private Mark trayMark = (Mark)(-1);
        private Hindreel.MainForm window;
        private HotkeyWindow hotkeys;
        private Osd osd;
        private bool exiting;
        private int pendingRefresh, saving;
        private System.Windows.Forms.Timer restartTimer, memTimer, recTimer;
        private bool recWarned;
        private CancellationTokenSource download;

        public bool DownloadBusy { get; private set; }
        public double DownloadProgress { get; private set; }
        public string DownloadError { get; private set; }
        public event Action ClipsChanged;

        public TrayApp(bool showWindow, bool preview)
        {
            this.preview = preview;
            invoker = new Control();
            invoker.CreateControl();
            Cfg = Settings.Load();
            L.Lang = Cfg.Language;
            Theme.Apply(Cfg.Theme);
            if (preview) return;

            Rec.Changed += Notify;
            menu = new ContextMenuStrip();
            menu.ShowImageMargin = false;
            menu.Padding = new Padding(2, 4, 2, 4);
            menu.Opening += delegate { BuildMenu(); };
            BuildMenu();
            tray = new NotifyIcon();
            tray.ContextMenuStrip = menu;
            tray.MouseClick += delegate(object s, MouseEventArgs e) { if (e.Button == MouseButtons.Left) OpenWindow(); };
            UpdateTray();
            tray.Visible = true;

            hotkeys = new HotkeyWindow();
            hotkeys.Pressed += OnHotkey;
            ApplyHotkeys();
            osd = new Osd();

            restartTimer = new System.Windows.Forms.Timer();
            restartTimer.Interval = 700;
            restartTimer.Tick += delegate { restartTimer.Stop(); StartEngine(); };
            memTimer = new System.Windows.Forms.Timer();
            memTimer.Interval = 60000;
            memTimer.Tick += delegate { TrimMemory(); };
            memTimer.Start();
            recTimer = new System.Windows.Forms.Timer();
            recTimer.Interval = 1000;
            recTimer.Tick += delegate { RecTick(); };

            if (Program.Packaged) { bool on = Startup.IsSet(); if (on != Cfg.StartWithWindows) { Cfg.StartWithWindows = on; Cfg.Save(); } }
            else if (Cfg.StartWithWindows != Startup.IsSet()) Startup.Set(Cfg.StartWithWindows);
            SystemEvents.UserPreferenceChanged += OnUserPreference;
            SystemEvents.DisplaySettingsChanged += OnDisplayChanged;
            SystemEvents.PowerModeChanged += OnPower;
            Log.Info("Started, version " + Program.Version);
            Install.RefreshShortcuts();
            ThreadPool.QueueUserWorkItem(delegate { StartEngine(); RecoverRecordings(); });
            if (showWindow) Post(OpenWindow);
            else Program.CloseSplash();
        }

        public void Post(Action a)
        {
            try { if (!invoker.IsDisposed) invoker.BeginInvoke(a); }
            catch { }
        }

        public RecState State { get { return preview ? FakeState : Rec.State; } }
        public bool Preview { get { return preview; } }
        public bool Saving { get { return saving > 0; } }

        private void StartEngine()
        {
            Rec.KeepSeconds = Cfg.BufferSeconds;
            Rec.Restart(Cfg);
        }

        public void RestartSoon()
        {
            if (preview) return;
            Rec.KeepSeconds = Cfg.BufferSeconds;
            restartTimer.Stop();
            restartTimer.Start();
        }

        private void TrimMemory()
        {
            try
            {
                GC.Collect();
                Native.SetProcessWorkingSetSize(Process.GetCurrentProcess().Handle, new IntPtr(-1), new IntPtr(-1));
            }
            catch { }
        }

        public void Notify()
        {
            if (Interlocked.Exchange(ref pendingRefresh, 1) == 1) return;
            Post(delegate
            {
                Interlocked.Exchange(ref pendingRefresh, 0);
                UpdateTray();
                if (window != null && !window.IsDisposed) window.RefreshState();
            });
        }

        public Mark CurrentMark
        {
            get
            {
                if (Saving) return Mark.Saving;
                if (Recording) return RecPaused ? Mark.RecPaused : Mark.Recording;
                RecState s = State;
                if (s == RecState.Running) return Mark.Ready;
                if (s == RecState.Failed || s == RecState.NoFfmpeg) return Mark.Problem;
                return Mark.Off;
            }
        }

        private void UpdateTray()
        {
            if (tray == null || exiting) return;
            Mark m = CurrentMark;
            if (m != trayMark)
            {
                trayMark = m;
                Icon old = trayIcon;
                trayIcon = Icons.MakeIcon(Math.Max(16, SystemInformation.SmallIconSize.Width), m);
                tray.Icon = trayIcon;
                if (old != null) old.Dispose();
            }
            string tip = "Hindreel\n" + StatusTitle();
            tray.Text = tip.Length > 63 ? tip.Substring(0, 63) : tip;
        }

        public string StatusTitle()
        {
            if (Recording) return L.F(RecPaused ? "stRecPaused" : "stRecording", Clock(RecSeconds));
            switch (State)
            {
                case RecState.Running: return L.T("stRunning");
                case RecState.Paused: return L.T("stPaused");
                case RecState.NoFfmpeg: return L.T("stNoFfmpeg");
                case RecState.Failed: return L.T("stFailed");
                default: return L.T("stStarting");
            }
        }

        public string StatusHint()
        {
            if (Recording)
            {
                Hindreel.Recording cur = Rec.Rec;
                if (cur != null && cur.Error != null) return cur.Error;
                if (State != RecState.Running) return State == RecState.Failed ? (Rec.Error ?? L.T("errCapture")) : L.T("hintStarting");
                Shortcut stop = KeyFor("record"), pause = KeyFor("pause");
                if (stop != null && pause != null) return L.F(RecPaused ? "hintRecPausedKeys" : "hintRecKeys", stop.Keys.Display(), pause.Keys.Display());
                if (stop != null) return L.F("hintRecStopKey", stop.Keys.Display());
                return L.T(RecPaused ? "hintRecPaused" : "hintRec");
            }
            switch (State)
            {
                case RecState.Running:
                    Shortcut best = null;
                    foreach (Shortcut s in Cfg.Shortcuts)
                        if (s.On && s.IsClip && !s.Keys.IsEmpty && !s.Taken && (best == null || Math.Abs(s.Seconds - 30) < Math.Abs(best.Seconds - 30))) best = s;
                    return best == null ? L.T("hintRunningNoKey") : L.F("hintRunning", best.Keys.Display(), L.Last(best.Seconds));
                case RecState.Paused: return L.T("hintPaused");
                case RecState.NoFfmpeg: return L.T("hintNoFfmpeg");
                case RecState.Failed: return Rec.Error ?? L.T("errCapture");
                default: return L.T("hintStarting");
            }
        }

        public void ApplyHotkeys()
        {
            if (hotkeys == null) return;
            hotkeys.Clear();
            HashSet<string> used = new HashSet<string>();
            for (int i = 0; i < Cfg.Shortcuts.Count; i++)
            {
                Shortcut s = Cfg.Shortcuts[i];
                s.Taken = false;
                if (!s.On || s.Keys.IsEmpty) continue;
                string k = s.Keys.Serialize();
                if (used.Contains(k)) continue;
                used.Add(k);
                if (!hotkeys.Register(i + 1, s.Keys))
                {
                    s.Taken = true;
                    Log.Warn("Shortcut " + s.Keys.Serialize() + " is used by another app");
                }
            }
        }

        public void SuspendHotkeys(bool off)
        {
            if (hotkeys == null) return;
            if (off) hotkeys.Clear(); else ApplyHotkeys();
        }

        private void OnHotkey(int id)
        {
            if (id < 1 || id > Cfg.Shortcuts.Count) return;
            Shortcut s = Cfg.Shortcuts[id - 1];
            if (s.Kind == "record") ToggleRecording();
            else if (s.Kind == "pause") ToggleRecordingPause();
            else SaveClip(s.Seconds);
        }

        public bool Recording { get { return preview ? FakeRecording > 0 : Rec.Rec != null; } }
        public bool RecPaused { get { return preview ? FakeRecording == 2 : Rec.Rec != null && Rec.Rec.Paused; } }
        public double RecSeconds { get { return preview ? 754 : Rec.Rec != null ? Rec.Rec.Seconds : 0; } }
        public long RecBytes { get { return preview ? 1503238553L : Rec.Rec != null ? Rec.Rec.Bytes : 0; } }
        public int FakeRecording;

        public Shortcut KeyFor(string kind)
        {
            foreach (Shortcut s in Cfg.Shortcuts) if (s.On && s.Kind == kind && !s.Keys.IsEmpty && !s.Taken) return s;
            return null;
        }

        public static string Clock(double seconds)
        {
            int t = (int)seconds;
            return t >= 3600 ? string.Format("{0}:{1:00}:{2:00}", t / 3600, t / 60 % 60, t % 60) : string.Format("{0:00}:{1:00}", t / 60, t % 60);
        }

        private System.Windows.Forms.Timer countTimer;
        private int countLeft;
        private Action countDone;
        private string countKey;

        public bool CountingDown { get { return countTimer != null && countTimer.Enabled; } }

        private void Lead(string key, Action act)
        {
            CancelCount();
            if (Cfg.Countdown)
            {
                countLeft = 3;
                countDone = act;
                countKey = key;
                if (countTimer == null)
                {
                    countTimer = new System.Windows.Forms.Timer();
                    countTimer.Interval = 1000;
                    countTimer.Tick += delegate
                    {
                        countLeft--;
                        if (countLeft > 0) { Show(true, L.F(countKey, countLeft), Monitors.OfForeground(), false); return; }
                        countTimer.Stop();
                        Action a = countDone;
                        countDone = null;
                        if (a != null) a();
                    };
                }
                Show(true, L.F(key, countLeft), Monitors.OfForeground(), Cfg.Sound);
                countTimer.Start();
                Notify();
                return;
            }
            if (Cfg.Sound)
            {
                Chime.Play(true);
                System.Windows.Forms.Timer t = new System.Windows.Forms.Timer();
                t.Interval = 550;
                t.Tick += delegate { t.Stop(); t.Dispose(); act(); };
                t.Start();
                return;
            }
            act();
        }

        private bool CancelCount()
        {
            if (!CountingDown) return false;
            countTimer.Stop();
            countDone = null;
            Notify();
            return true;
        }

        public void ToggleRecording()
        {
            if (CancelCount() && !Recording) { Show(false, L.T("osdCancelled"), Monitors.OfForeground(), false); return; }
            if (Recording) StopRecording(null);
            else StartRecording();
        }

        public void StartRecording()
        {
            if (preview || Recording) return;
            if (Cfg.Paused)
            {
                Cfg.Paused = false;
                Cfg.Save();
                ThreadPool.QueueUserWorkItem(delegate { StartEngine(); });
            }
            else if (State == RecState.Starting)
            {
                Show(false, L.T("osdNotReady"));
                return;
            }
            else if (State != RecState.Running)
            {
                Show(false, L.T("errNotRunning"));
                return;
            }
            string app = Cfg.NameAfterApp ? ActiveApp.Name() : null;
            Lead("osdRecIn", delegate { WhenReady(delegate
            {
                if (Recording) return;
                string err = Rec.StartRecording(Cfg.ClipFolder, Cfg.Format, app);
                if (err != null)
                {
                    Show(false, L.T("osdRecFailed") + ". " + err);
                    return;
                }
                recWarned = false;
                recTimer.Start();
                Show(true, L.T("osdRecStarted"), Monitors.OfForeground(), false);
                Notify();
            }); });
        }

        private void WhenReady(Action act)
        {
            if (State == RecState.Running) { act(); return; }
            int waited = 0;
            System.Windows.Forms.Timer t = new System.Windows.Forms.Timer();
            t.Interval = 250;
            t.Tick += delegate
            {
                waited += 250;
                if (State == RecState.Running) { t.Stop(); t.Dispose(); act(); return; }
                if (waited < 20000 && State != RecState.Failed && !Cfg.Paused) return;
                t.Stop();
                t.Dispose();
                Show(false, L.T("osdRecFailed") + ". " + L.T("osdNotReady"), Monitors.OfForeground(), false);
            };
            t.Start();
        }

        public void ToggleRecordingPause()
        {
            if (!Recording) return;
            if (CancelCount()) { Show(false, L.T("osdRecPaused"), Monitors.OfForeground(), false); return; }
            if (!RecPaused)
            {
                Rec.PauseRecording(true);
                Show(true, L.T("osdRecPaused"));
                Notify();
                return;
            }
            Lead("osdResumeIn", delegate
            {
                if (!Recording || !RecPaused) return;
                Rec.PauseRecording(false);
                Show(true, L.T("osdRecResumed"), Monitors.OfForeground(), false);
                Notify();
            });
        }

        public void StopRecording(string why)
        {
            CancelCount();
            if (!Recording) return;
            recTimer.Stop();
            MonitorInfo mon = Monitors.OfForeground();
            Interlocked.Increment(ref saving);
            UpdateTray();
            ThreadPool.QueueUserWorkItem(delegate
            {
                ClipResult r = Rec.StopRecording();
                Interlocked.Decrement(ref saving);
                Post(delegate
                {
                    UpdateTray();
                    if (r == null) return;
                    if (r.Error == null) Show(true, (why != null ? why + ". " : "") + L.F("osdRecSaved", L.Duration(r.Seconds)), mon);
                    else Show(false, (why != null ? why + ". " : L.T("osdFailed") + ". ") + r.Error, mon);
                    Action h = ClipsChanged;
                    if (h != null) h();
                });
            });
        }

        private void RecTick()
        {
            Hindreel.Recording r = Rec.Rec;
            if (r == null) { recTimer.Stop(); return; }
            if (r.Error != null)
            {
                StopRecording(L.T("osdRecStopped"));
                return;
            }
            long free = Space.Free(r.Folder);
            if (free >= 0 && free < r.Bytes + Space.Margin)
            {
                Log.Warn("Recording stopped, " + free / 1048576 + " MB left on " + Space.Drive(r.Folder));
                StopRecording(L.F("osdRecSpace", Space.Drive(r.Folder)));
                return;
            }
            if (!recWarned && free >= 0 && free < r.Bytes + Space.Margin + 2L * 1024 * 1024 * 1024)
            {
                recWarned = true;
                Show(false, L.F("osdLowSpace", Space.Drive(r.Folder), L.Size(free)));
            }
            Notify();
        }

        public string SpaceText()
        {
            long free = preview ? 128849018880L : Space.Free(Cfg.ClipFolder);
            if (free < 0) return "";
            return L.F("freeOn", L.Size(free), Space.Drive(Cfg.ClipFolder));
        }

        private void RecoverRecordings()
        {
            string folder = Cfg.ClipFolder;
            foreach (string dir in Hindreel.Recording.Leftovers(folder))
            {
                ClipResult r = Hindreel.Recording.Recover(dir, folder);
                if (r.Error == null) Post(delegate { Show(true, L.T("osdRecovered")); Action h = ClipsChanged; if (h != null) h(); });
            }
        }

        public void SaveClip(int seconds)
        {
            if (State != RecState.Running)
            {
                Show(false, L.T("errNotRunning"));
                return;
            }
            string app = Cfg.NameAfterApp ? ActiveApp.Name() : null;
            MonitorInfo mon = Monitors.OfForeground();
            Interlocked.Increment(ref saving);
            UpdateTray();
            string folder = Cfg.ClipFolder, format = Cfg.Format;
            ThreadPool.QueueUserWorkItem(delegate
            {
                ClipResult r = Rec.Save(seconds, folder, format, app);
                Interlocked.Decrement(ref saving);
                Post(delegate
                {
                    UpdateTray();
                    if (r.Error == null) Show(true, L.F("osdSaved", L.Duration(r.Seconds)), mon);
                    else Show(false, L.T("osdFailed") + ". " + r.Error, mon);
                    Action h = ClipsChanged;
                    if (h != null) h();
                });
            });
        }

        private void Show(bool ok, string text) { Show(ok, text, Monitors.OfForeground()); }

        private void Show(bool ok, string text, MonitorInfo mon)
        {
            Show(ok, text, mon, Cfg.Sound);
        }

        private void Show(bool ok, string text, MonitorInfo mon, bool sound)
        {
            if (sound) Chime.Play(ok);
            if (Cfg.Message && osd != null) osd.Flash(text, ok, mon);
        }

        public List<ClipFile> Clips(int max)
        {
            List<ClipFile> list = new List<ClipFile>();
            try
            {
                DirectoryInfo d = new DirectoryInfo(Cfg.ClipFolder);
                if (!d.Exists) return list;
                foreach (FileInfo f in d.GetFiles())
                {
                    string ext = f.Extension.ToLowerInvariant();
                    if (ext != ".mp4" && ext != ".mkv") continue;
                    ClipFile c = new ClipFile();
                    c.Path = f.FullName;
                    c.Time = f.LastWriteTime;
                    c.Bytes = f.Length;
                    list.Add(c);
                }
            }
            catch (Exception ex) { Log.Warn("Clips: " + ex.Message); }
            list.Sort(delegate(ClipFile a, ClipFile b) { return b.Time.CompareTo(a.Time); });
            if (list.Count > max) list.RemoveRange(max, list.Count - max);
            return list;
        }

        public void DeleteClip(string path)
        {
            try
            {
                Microsoft.VisualBasic.FileIO.FileSystem.DeleteFile(path, Microsoft.VisualBasic.FileIO.UIOption.OnlyErrorDialogs, Microsoft.VisualBasic.FileIO.RecycleOption.SendToRecycleBin);
                string t = Thumbs.For(path);
                if (File.Exists(t)) File.Delete(t);
                Log.Info("Deleted " + path);
            }
            catch (Exception ex) { Log.Warn("Delete: " + ex.Message); }
            Action h = ClipsChanged;
            if (h != null) h();
        }

        public void TogglePause()
        {
            Cfg.Paused = !Cfg.Paused;
            Cfg.Save();
            if (Recording && Cfg.Paused && !RecPaused) Rec.PauseRecording(true);
            Log.Info(Cfg.Paused ? "Paused" : "Resumed");
            ThreadPool.QueueUserWorkItem(delegate { StartEngine(); });
        }

        public void StartDownload()
        {
            if (DownloadBusy) return;
            DownloadBusy = true;
            DownloadError = null;
            DownloadProgress = 0;
            download = new CancellationTokenSource();
            CancellationToken token = download.Token;
            Notify();
            Thread t = new Thread(delegate()
            {
                try
                {
                    Ffmpeg.Download(delegate(double p) { DownloadProgress = p; Notify(); }, token);
                    if (Ffmpeg.Blocked(Ffmpeg.LocalPath)) DownloadError = L.T("ffBlocked");
                }
                catch (OperationCanceledException) { }
                catch (Exception ex)
                {
                    Log.Error("FFmpeg download: " + ex.Message);
                    DownloadError = ex.Message;
                }
                DownloadBusy = false;
                Notify();
                if (DownloadError == null && Ffmpeg.Ready) StartEngine();
            });
            t.IsBackground = true;
            t.Start();
        }

        public void PickFfmpeg(IWin32Window owner)
        {
            using (OpenFileDialog d = new OpenFileDialog())
            {
                d.Filter = "ffmpeg.exe|ffmpeg.exe";
                d.Title = "FFmpeg";
                if (d.ShowDialog(owner) != DialogResult.OK) return;
                Cfg.FfmpegPath = d.FileName;
                Cfg.Save();
                Ffmpeg.Forget();
                Log.Info("FFmpeg chosen: " + d.FileName);
                ThreadPool.QueueUserWorkItem(delegate { StartEngine(); });
            }
        }

        private void BuildMenu()
        {
            Palette p = Theme.P;
            MonitorInfo mon = Monitors.AtCursor();
            float px = 14f * (mon == null ? 1f : mon.Dpi / 96f);
            menu.Items.Clear();
            menu.Font = Fonts.Body(px);
            menu.Renderer = new MenuRenderer();
            menu.BackColor = p.Surface;
            ToolStripMenuItem title = new ToolStripMenuItem("Hindreel");
            title.Enabled = false;
            title.Font = Fonts.Strong(px);
            menu.Items.Add(title);
            menu.Items.Add(new ToolStripSeparator());
            List<int> seen = new List<int>();
            foreach (Shortcut s in Cfg.Shortcuts)
            {
                if (!s.On || !s.IsClip || seen.Contains(s.Seconds)) continue;
                seen.Add(s.Seconds);
                int secs = s.Seconds;
                ToolStripMenuItem it = new ToolStripMenuItem(L.Cap(L.F("menuSave", L.Last(secs))), null, delegate { SaveClip(secs); });
                it.Enabled = State == RecState.Running;
                if (!s.Keys.IsEmpty) it.ShortcutKeyDisplayString = s.Keys.Display();
                menu.Items.Add(it);
            }
            if (seen.Count > 0) menu.Items.Add(new ToolStripSeparator());
            Shortcut rk = KeyFor("record"), pk = KeyFor("pause");
            ToolStripMenuItem recItem = new ToolStripMenuItem(L.T(Recording ? "stopRecording" : "startRecording"), null, delegate { ToggleRecording(); });
            if (rk != null) recItem.ShortcutKeyDisplayString = rk.Keys.Display();
            menu.Items.Add(recItem);
            if (Recording)
            {
                ToolStripMenuItem pi = new ToolStripMenuItem(L.T(RecPaused ? "resumeRecording" : "pauseRecording"), null, delegate { ToggleRecordingPause(); });
                if (pk != null) pi.ShortcutKeyDisplayString = pk.Keys.Display();
                menu.Items.Add(pi);
            }
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(new ToolStripMenuItem(L.T(Cfg.Paused ? "resume" : "pause"), null, delegate { TogglePause(); }));
            menu.Items.Add(new ToolStripMenuItem(L.T("menuFolder"), null, delegate { OpenFolder(); }));
            menu.Items.Add(new ToolStripMenuItem(L.T("menuOpen"), null, delegate { OpenWindow(); }));
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(new ToolStripMenuItem(L.T("menuQuit"), null, delegate { ExitApp(); }));
        }

        public void OpenFolder()
        {
            try { Directory.CreateDirectory(Cfg.ClipFolder); } catch { }
            Program.OpenPath(Cfg.ClipFolder);
        }

        public void OpenWindow()
        {
            if (exiting) return;
            if (window != null && !window.IsDisposed)
            {
                if (window.WindowState == FormWindowState.Minimized) window.WindowState = FormWindowState.Normal;
                window.Activate();
                return;
            }
            window = new Hindreel.MainForm(this, Hindreel.MainForm.PageHome);
            window.FormClosed += delegate { window = null; TrimMemory(); };
            window.Show();
            window.Activate();
            Program.CloseSplash();
        }

        public void SetLanguage(string lang)
        {
            Cfg.Language = lang;
            L.Lang = lang;
            Cfg.Save();
            UpdateTray();
            if (window != null) window.Rebuild();
        }

        public void SetTheme(string theme)
        {
            Cfg.Theme = theme;
            Cfg.Save();
            Theme.Apply(theme);
            if (window != null) window.Rebuild();
        }

        private void OnUserPreference(object sender, UserPreferenceChangedEventArgs e)
        {
            if (Cfg.Theme != "system") return;
            Post(delegate
            {
                bool dark = Theme.SystemIsDark();
                if (dark == Theme.P.Dark) return;
                Theme.Apply("system");
                if (window != null) window.Rebuild();
            });
        }

        private void OnDisplayChanged(object sender, EventArgs e)
        {
            Log.Info("Display settings changed");
            Post(RestartSoon);
        }

        private void OnPower(object sender, PowerModeChangedEventArgs e)
        {
            if (e.Mode == PowerModes.Resume)
            {
                Log.Info("Resumed from sleep");
                Post(RestartSoon);
            }
        }

        public void ExitApp()
        {
            if (exiting) return;
            exiting = true;
            Log.Info("Quit");
            try { SystemEvents.UserPreferenceChanged -= OnUserPreference; } catch { }
            try { SystemEvents.DisplaySettingsChanged -= OnDisplayChanged; } catch { }
            try { SystemEvents.PowerModeChanged -= OnPower; } catch { }
            if (window != null && !window.IsDisposed) window.Close();
            if (tray != null) { tray.Visible = false; tray.Dispose(); }
            if (hotkeys != null) hotkeys.Dispose();
            if (download != null) download.Cancel();
            if (Rec.Rec != null) { if (recTimer != null) recTimer.Stop(); try { Rec.StopRecording(); } catch (Exception ex) { Log.Error("Recording on quit: " + ex.Message); } }
            Rec.Dispose();
            ExitThread();
        }
    }
}
'@,
@'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class TextField : Painted
    {
        private readonly TextBox box;
        public event EventHandler Changed;

        public TextField(float sc, string value, int width) : base(sc)
        {
            Cursor = Cursors.IBeam;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Size = new Size(width, D(40));
            box = new TextBox();
            box.BorderStyle = BorderStyle.None;
            box.Font = Fonts.Body(14f * sc);
            box.Text = value;
            box.MaxLength = 40;
            box.BackColor = Theme.P.Surface2;
            box.ForeColor = Theme.P.Text;
            box.Bounds = new Rectangle(D(14), (Height - box.PreferredHeight) / 2, Width - D(28), box.PreferredHeight);
            box.TextChanged += delegate { EventHandler h = Changed; if (h != null) h(this, EventArgs.Empty); };
            box.GotFocus += delegate { Invalidate(); };
            box.LostFocus += delegate { Invalidate(); };
            Controls.Add(box);
        }

        public string Value { get { return box.Text; } set { box.Text = value; } }

        public bool Digits
        {
            set { if (value) box.KeyPress += delegate(object s, KeyPressEventArgs e) { if (!char.IsDigit(e.KeyChar) && !char.IsControl(e.KeyChar)) e.Handled = true; }; }
        }

        public void FocusBox() { box.Focus(); box.SelectAll(); }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            box.Focus();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            bool on = box.Focused;
            RectangleF r = new RectangleF(Sc, Sc, Width - 2 * Sc - 1, Height - 2 * Sc - 1);
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(p.Surface2))
            using (Pen pen = new Pen(on ? p.Orange : p.Border, on ? 1.6f * Sc : Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
        }
    }

    internal sealed class ProgressLine : Painted
    {
        private double value;

        public ProgressLine(float sc, int width) : base(sc)
        {
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Cursor = Cursors.Default;
            Size = new Size(width, D(6));
        }

        public double Value
        {
            get { return value; }
            set { this.value = Math.Max(0, Math.Min(1, value)); Invalidate(); }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            using (GraphicsPath path = Icons.Rounded(r, r.Height / 2f))
            using (SolidBrush br = new SolidBrush(p.Track))
                g.FillPath(br, path);
            if (value > 0)
            {
                RectangleF f = new RectangleF(0, 0, Math.Max(r.Height, (float)(r.Width * value)), r.Height);
                using (GraphicsPath path = Icons.Rounded(f, r.Height / 2f))
                using (SolidBrush br = new SolidBrush(p.Orange))
                    g.FillPath(br, path);
            }
        }
    }

    internal sealed class KeyBox : Painted
    {
        private HotkeySpec value;
        private string temp;
        public event EventHandler Changed;
        public event Action<bool> Recording;

        public KeyBox(float sc, HotkeySpec value) : base(sc)
        {
            this.value = value == null ? new HotkeySpec() : value.Clone();
            Size = new Size(D(176), D(40));
            TabStop = true;
        }

        public HotkeySpec Value
        {
            get { return value.Clone(); }
            set { this.value = value == null ? new HotkeySpec() : value.Clone(); Invalidate(); }
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (!Focused) Focus();
        }

        protected override void OnGotFocus(EventArgs e)
        {
            temp = L.T("recording");
            RaiseRecording(true);
            base.OnGotFocus(e);
        }

        protected override void OnLostFocus(EventArgs e)
        {
            temp = null;
            RaiseRecording(false);
            base.OnLostFocus(e);
        }

        private void RaiseRecording(bool on)
        {
            Action<bool> h = Recording;
            if (h != null) h(on);
        }

        protected override bool IsInputKey(Keys keyData) { return true; }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (!Focused) return base.ProcessCmdKey(ref msg, keyData);
            Keys key = keyData & Keys.KeyCode;
            Keys mods = keyData & Keys.Modifiers;
            if (key == Keys.Tab && mods == Keys.None) return base.ProcessCmdKey(ref msg, keyData);
            Record(key, mods);
            return true;
        }

        private void Record(Keys key, Keys mods)
        {
            bool win = (Native.GetKeyState(0x5B) & 0x8000) != 0 || (Native.GetKeyState(0x5C) & 0x8000) != 0;
            bool modifierOnly = key == Keys.ControlKey || key == Keys.ShiftKey || key == Keys.Menu || key == Keys.LWin || key == Keys.RWin || key == Keys.None;
            if (modifierOnly)
            {
                string t = "";
                if ((mods & Keys.Control) != 0) t += "Ctrl + ";
                if ((mods & Keys.Alt) != 0) t += "Alt + ";
                if ((mods & Keys.Shift) != 0) t += L.T("keyShift") + " + ";
                if (win) t += "Win + ";
                temp = t.Length > 0 ? t + "..." : L.T("recording");
                Invalidate();
                return;
            }
            if (mods == Keys.None && !win)
            {
                if (key == Keys.Escape) { Done(); return; }
                if (key == Keys.Back || key == Keys.Delete) { Commit(new HotkeySpec()); return; }
                bool fkey = key >= Keys.F1 && key <= Keys.F24;
                if (!fkey && key != Keys.Pause && key != Keys.Scroll)
                {
                    temp = L.T("addModifier");
                    Invalidate();
                    return;
                }
            }
            HotkeySpec h = new HotkeySpec();
            h.Key = key;
            h.Ctrl = (mods & Keys.Control) != 0;
            h.Alt = (mods & Keys.Alt) != 0;
            h.Shift = (mods & Keys.Shift) != 0;
            h.Win = win;
            Commit(h);
        }

        private void Commit(HotkeySpec h)
        {
            value = h;
            temp = null;
            Invalidate();
            EventHandler ev = Changed;
            if (ev != null) ev(this, EventArgs.Empty);
            Done();
        }

        private void Done()
        {
            Form f = FindForm();
            if (f != null && f.ActiveControl == this) f.ActiveControl = null;
            temp = null;
            Invalidate();
        }

        protected override void OnKeyUp(KeyEventArgs e)
        {
            base.OnKeyUp(e);
            if (Focused && temp != null && (temp.EndsWith("...") || temp == L.T("addModifier")) && Control.ModifierKeys == Keys.None)
            {
                temp = L.T("recording");
                Invalidate();
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(Sc, Sc, Width - 2 * Sc - 1, Height - 2 * Sc - 1);
            bool rec = Focused;
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(rec ? p.OrangeSoft : (Hover ? p.HoverFill : p.Surface2)))
            using (Pen pen = new Pen(rec ? p.Orange : p.Border, rec ? 1.6f * Sc : Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            string text = rec && temp != null ? temp : value.Display();
            Color c = rec ? p.Text : (value.IsEmpty ? p.Faint : p.Text);
            TextRenderer.DrawText(g, text, Fonts.Strong(13.5f * Sc), ClientRectangle, c,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
        }
    }

    internal sealed class MenuRenderer : ToolStripProfessionalRenderer
    {
        public MenuRenderer() : base(new MenuColors()) { RoundedEdges = false; }

        protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e)
        {
            Palette p = Theme.P;
            e.TextColor = e.Item.Enabled ? p.Text : p.Muted;
            base.OnRenderItemText(e);
        }
    }
    internal sealed class MenuColors : ProfessionalColorTable
    {
        private static Palette P { get { return Theme.P; } }
        public override Color MenuItemSelected { get { return P.HoverFill; } }
        public override Color MenuItemBorder { get { return P.HoverFill; } }
        public override Color MenuBorder { get { return P.Border; } }
        public override Color ToolStripDropDownBackground { get { return P.Surface; } }
        public override Color ImageMarginGradientBegin { get { return P.Surface; } }
        public override Color ImageMarginGradientMiddle { get { return P.Surface; } }
        public override Color ImageMarginGradientEnd { get { return P.Surface; } }
        public override Color SeparatorDark { get { return P.Border; } }
        public override Color SeparatorLight { get { return P.Surface; } }
    }

    internal sealed class Choice : Painted
    {
        private readonly string[] items;
        private int selected;
        public event EventHandler Changed;

        public Choice(float sc, string[] items, int selected, int width) : base(sc)
        {
            this.items = items;
            this.selected = Math.Max(0, Math.Min(items.Length - 1, selected));
            int w = width;
            Font f = Fonts.Body(14f * sc);
            foreach (string s in items) w = Math.Max(w, TextRenderer.MeasureText(s, f).Width + D(64));
            Size = new Size(Math.Min(w, D(360)), D(38));
        }

        public int SelectedIndex { get { return selected; } }

        protected override void OnClick(EventArgs e)
        {
            base.OnClick(e);
            Open();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter || e.KeyCode == Keys.Down) { Open(); e.Handled = true; }
            base.OnKeyDown(e);
        }

        private void Open()
        {
            ContextMenuStrip m = new ContextMenuStrip();
            m.ShowImageMargin = false;
            m.ShowCheckMargin = false;
            m.Renderer = new MenuRenderer();
            m.BackColor = Theme.P.Surface;
            m.Font = Fonts.Body(14f * Sc);
            m.Padding = new Padding(2, 4, 2, 4);
            for (int i = 0; i < items.Length; i++)
            {
                int index = i;
                ToolStripMenuItem it = new ToolStripMenuItem(items[i], null, delegate { Select(index); });
                if (i == selected) it.Font = Fonts.Strong(14f * Sc);
                it.Padding = new Padding(D(6), D(5), D(6), D(5));
                m.Items.Add(it);
            }
            m.MinimumSize = new Size(Width, 0);
            m.Closed += delegate { BeginInvoke((Action)m.Dispose); };
            m.Show(this, new Point(0, Height + D(4)));
        }

        private void Select(int i)
        {
            if (i == selected) return;
            selected = i;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(Hover ? p.HoverFill : p.Surface2))
            using (Pen pen = new Pen(p.Border, Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            Rectangle tr = new Rectangle(D(14), 0, Width - D(48), Height);
            TextRenderer.DrawText(g, items.Length > 0 ? items[selected] : "", Fonts.Body(14f * Sc), tr, p.Text,
                TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
            Icons.Draw(g, Glyphs.Chevron, new RectangleF(Width - D(34), (Height - D(20)) / 2f, D(20), D(20)), p.Muted, 1.8f * Sc);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 10 * Sc);
        }
    }

    internal sealed class Slider : Painted
    {
        private readonly int min, max, step;
        private int value;
        private bool dragging;
        public event EventHandler Changed;
        public event EventHandler Committed;

        public Slider(float sc, int min, int max, int step, int value, int width) : base(sc)
        {
            this.min = min;
            this.max = max;
            this.step = Math.Max(1, step);
            this.value = Clamp(value);
            Size = new Size(width, D(38));
        }

        public int Value { get { return value; } }

        private int Clamp(int v)
        {
            v = (int)Math.Round((double)v / step) * step;
            return Math.Max(min, Math.Min(max, v));
        }

        private int LabelWidth { get { return D(58); } }
        private float TrackLeft { get { return D(10); } }
        private float TrackRight { get { return Width - LabelWidth - D(10); } }

        private float KnobX { get { return TrackLeft + (TrackRight - TrackLeft) * (value - min) / (float)(max - min); } }

        private void SetFrom(int x)
        {
            float t = (x - TrackLeft) / Math.Max(1f, TrackRight - TrackLeft);
            Set(Clamp(min + (int)Math.Round(t * (max - min))));
        }

        private void Set(int v)
        {
            if (v == value) return;
            value = v;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        private void Commit()
        {
            EventHandler h = Committed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (!Enabled || e.Button != MouseButtons.Left) return;
            Focus();
            dragging = true;
            Capture = true;
            SetFrom(e.X);
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if (dragging) SetFrom(e.X);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            if (!dragging) return;
            dragging = false;
            Capture = false;
            Commit();
        }

        protected override bool IsInputKey(Keys keyData)
        {
            return keyData == Keys.Left || keyData == Keys.Right || base.IsInputKey(keyData);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            int v = value;
            if (e.KeyCode == Keys.Left || e.KeyCode == Keys.Down) v -= step;
            else if (e.KeyCode == Keys.Right || e.KeyCode == Keys.Up) v += step;
            else if (e.KeyCode == Keys.Home) v = min;
            else if (e.KeyCode == Keys.End) v = max;
            else { base.OnKeyDown(e); return; }
            Set(Clamp(v));
            Commit();
            e.Handled = true;
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            float cy = Height / 2f, th = 6 * Sc;
            Color fill = Enabled ? (Hover || dragging ? p.OrangeHover : p.Orange) : p.Faint;
            using (GraphicsPath track = Icons.Rounded(new RectangleF(TrackLeft, cy - th / 2, TrackRight - TrackLeft, th), th / 2))
            using (SolidBrush br = new SolidBrush(p.Track))
                g.FillPath(br, track);
            float kx = KnobX;
            if (kx - TrackLeft > 1)
                using (GraphicsPath done = Icons.Rounded(new RectangleF(TrackLeft, cy - th / 2, kx - TrackLeft, th), th / 2))
                using (SolidBrush br = new SolidBrush(fill))
                    g.FillPath(br, done);
            float kr = (dragging ? 10 : 9) * Sc;
            using (SolidBrush br = new SolidBrush(fill))
                g.FillEllipse(br, kx - kr, cy - kr, kr * 2, kr * 2);
            using (SolidBrush br = new SolidBrush(Theme.Charcoal))
                g.FillEllipse(br, kx - kr * 0.42f, cy - kr * 0.42f, kr * 0.84f, kr * 0.84f);
            if (ShowRing)
                using (Pen pen = new Pen(Color.FromArgb(110, p.Orange), 2f * Sc))
                    g.DrawEllipse(pen, kx - kr - 3 * Sc, cy - kr - 3 * Sc, (kr + 3 * Sc) * 2, (kr + 3 * Sc) * 2);
            Rectangle lr = new Rectangle(Width - LabelWidth, 0, LabelWidth, Height);
            TextRenderer.DrawText(g, value + " %", Fonts.Strong(13.5f * Sc), lr, Enabled ? p.Text : p.Faint,
                TextFormatFlags.Right | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
        }
    }

    internal sealed class IconButton : Painted
    {
        private Glyphs glyph;
        private bool active;
        private readonly bool danger;

        public Glyphs Glyph { get { return glyph; } set { glyph = value; Invalidate(); } }
        public bool Active { get { return active; } set { active = value; Invalidate(); } }

        public IconButton(float sc, Glyphs glyph, string tip, bool danger, EventHandler click) : base(sc)
        {
            this.glyph = glyph;
            this.danger = danger;
            Size = new Size(D(36), D(36));
            AccessibleName = tip;
            if (click != null) Click += click;
            if (!string.IsNullOrEmpty(tip))
            {
                ToolTip t = new ToolTip();
                t.SetToolTip(this, tip);
                Disposed += delegate { t.Dispose(); };
            }
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) { OnClick(EventArgs.Empty); e.Handled = true; }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            if (Hover || active)
                using (GraphicsPath path = Icons.Rounded(r, 9 * Sc))
                using (SolidBrush br = new SolidBrush(active ? p.OrangeSoft : p.HoverFill))
                    g.FillPath(br, path);
            Color c = active ? p.Text : Hover ? (danger ? p.Danger : p.Text) : p.Muted;
            float s = D(20);
            Icons.Draw(g, glyph, new RectangleF((Width - s) / 2f, (Height - s) / 2f, s, s), c, 1.7f * Sc);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 9 * Sc);
        }
    }
}
'@
)

try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    if (-not $quiet) { try { $splash = Show-Splash } catch { $splash = $null } }
    $joined = [string]::Join("`n", [string[]]$sources)
    $sha = [Security.Cryptography.SHA256]::Create()
    $hash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($joined))).Replace('-', '').Substring(0, 24)
    $cacheDir = Join-Path $env:LOCALAPPDATA 'Hindreel\cache'
    $cacheFile = Join-Path $cacheDir ($hash + '.bin')
    $assembly = $null
    if (Test-Path $cacheFile) {
        try { $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($cacheFile)) } catch { $assembly = $null }
    }
    if ($null -eq $assembly) {
        $provider = New-Object Microsoft.CSharp.CSharpCodeProvider
        $cp = New-Object System.CodeDom.Compiler.CompilerParameters
        $out = Join-Path ([IO.Path]::GetTempPath()) ('Hindreel-' + [Guid]::NewGuid().ToString('N') + '.dll')
        $cp.GenerateInMemory = $false
        $cp.GenerateExecutable = $false
        $cp.OutputAssembly = $out
        $cp.CompilerOptions = '/optimize+'
        foreach ($r in 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll','System.Management.dll','Microsoft.VisualBasic.dll','System.IO.Compression.dll','System.IO.Compression.FileSystem.dll') {
            [void]$cp.ReferencedAssemblies.Add($r)
        }
        if ($splash) { [System.Windows.Forms.Application]::DoEvents() }
        $result = $provider.CompileAssemblyFromSource($cp, [string[]]$sources)
        if ($result.Errors.HasErrors) {
            $msg = ($result.Errors | Where-Object { -not $_.IsWarning } | Select-Object -First 5 | ForEach-Object { $_.ToString() }) -join "`n"
            throw "Hindreel could not start:`n$msg"
        }
        $bytes = [IO.File]::ReadAllBytes($out)
        Remove-Item $out -ErrorAction SilentlyContinue
        Remove-Item ([IO.Path]::ChangeExtension($out, '.pdb')) -ErrorAction SilentlyContinue
        try {
            New-Item -ItemType Directory -Force $cacheDir | Out-Null
            Get-ChildItem $cacheDir -Filter *.bin -ErrorAction SilentlyContinue | Remove-Item -ErrorAction SilentlyContinue
            [IO.File]::WriteAllBytes($cacheFile, $bytes)
        } catch { }
        $assembly = [Reflection.Assembly]::Load($bytes)
    }
    if ($splash) { [System.Windows.Forms.Application]::DoEvents() }
    $program = $assembly.GetType('Hindreel.Program')
    $method = $program.GetMethod('RunFromScript', [Type[]]@([string], [string[]], [object]))
    $splashObj = $null
    if ($splash) { $splashObj = $splash.psobject.BaseObject }
    $code = $method.Invoke($null, [object[]]@($scriptPath, [string[]]$args, $splashObj))
    exit $code
}
catch {
    $err = $_.Exception
    while ($err.InnerException) { $err = $err.InnerException }
    if ($splash) { try { $splash.Close() } catch { } }
    try {
        $logDir = Join-Path (Split-Path -Parent (Split-Path -Parent $scriptPath)) 'logs'
        New-Item -ItemType Directory -Force $logDir | Out-Null
        Add-Content -Path (Join-Path $logDir 'Hindreel.log') -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff') + ' ERROR launcher: ' + $err.ToString())
    } catch { }
    if (-not $quiet) { [System.Windows.Forms.MessageBox]::Show($err.Message, 'Hindreel', 'OK', 'Error') | Out-Null }
    else { Write-Host $err.ToString() }
    exit 1
}
