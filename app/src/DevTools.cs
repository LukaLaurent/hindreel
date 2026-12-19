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
