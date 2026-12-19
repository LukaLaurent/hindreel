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
