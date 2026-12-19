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
