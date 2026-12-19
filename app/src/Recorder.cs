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
