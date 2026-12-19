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
