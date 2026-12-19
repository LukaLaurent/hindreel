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
