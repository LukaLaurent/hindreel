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
[assembly: AssemblyVersion("1.2.0.0")]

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
