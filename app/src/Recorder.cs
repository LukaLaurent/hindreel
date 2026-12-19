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

        public void SetMuted(string[] exes)
        {
            AudioSource s = sysAudio;
            if (s != null) s.Muted = exes;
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
            if (sysAudio != null) { sysAudio.Dispose(); sysAudio = null; }
            if (micAudio != null) { micAudio.Dispose(); micAudio = null; }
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
            while (!stopping && gen == generation)
            {
                Plan plan = plans[level];
                bool produced;
                int code = RunOnce(cfg, plan, gen, out produced);
                if (stopping || gen != generation) return;
                if (produced)
                {
                    levelOk = level;
                    levelKey = key;
                    failures = 0;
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
        }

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

            foreach (string e in encs)
                if (!scale && e != "intel")
                    plans.Add(MakePlan(e + " direct", key, device, src, EncoderArgs(e, kbps, fps), e));
            foreach (string e in encs)
            {
                string down = src + ",hwdownload,format=bgra" + (scale ? ",scale=" + w + ":" + h + ":flags=bilinear" : "") + ",format=nv12";
                plans.Add(MakePlan(e + " copy", key, device, down, EncoderArgs(e, kbps, fps), e));
            }
            if (cfg.Encoder != "gpu" || encs.Count == 0)
            {
                string cpu = src + ",hwdownload,format=bgra" + (scale ? ",scale=" + w + ":" + h + ":flags=bilinear" : "") + ",format=yuv420p";
                plans.Add(MakePlan("cpu", key, device, cpu, EncoderArgs("cpu", kbps, fps), "cpu"));
            }
            Detail = w + " x " + h + ", " + fps + " fps, " + (kbps / 1000.0).ToString("0.#", CultureInfo.InvariantCulture) + " Mbit/s";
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
                sysAudio.Muted = cfg.MutedExes;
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
            if (sysAudio != null) sysAudio.Start();
            if (micAudio != null) micAudio.Start();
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
                    r.Error = L.T("errSave");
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
                r.Error = ex.Message;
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
