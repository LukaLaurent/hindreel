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

        public void Start() { thread.Start(); }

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

            public void Dispose()
            {
                try { if (Client != null) Client.Stop(); } catch { }
                if (Reader != null) Marshal.ReleaseComObject(Reader);
                if (Client != null) Marshal.ReleaseComObject(Client);
                if (Device != null) Marshal.ReleaseComObject(Device);
                Reader = null; Client = null; Device = null;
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

        private void Run()
        {
            IMMDeviceEnumerator en = null;
            Capture cap = null;
            try
            {
                IAsyncResult ar = pipe.BeginWaitForConnection(null, null);
                while (!ar.AsyncWaitHandle.WaitOne(200)) if (stop) return;
                pipe.EndWaitForConnection(ar);
                en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo();
                List<float> pending = new List<float>(Rate);
                byte[] outBuf = new byte[Rate * 8];
                Stopwatch clock = Stopwatch.StartNew();
                long written = 0;
                long nextRetry = 0, nextDefaultCheck = 2000;
                int failures = 0;
                while (!stop)
                {
                    long now = clock.ElapsedMilliseconds;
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
                    bool got = false;
                    if (cap != null)
                    {
                        try { got = Drain(cap, pending); }
                        catch (Exception ex)
                        {
                            Log.Warn("Audio " + label + " lost: " + ex.Message);
                            cap.Dispose();
                            cap = null;
                            nextRetry = now + 1000;
                        }
                    }
                    long expected = clock.ElapsedTicks * Rate / Stopwatch.Frequency;
                    int frames = pending.Count / 2;
                    long ahead = written + frames - expected;
                    if (ahead > Rate / 10)
                    {
                        int drop = (int)Math.Min(frames, ahead - Rate / 40);
                        pending.RemoveRange(0, drop * 2);
                        frames -= drop;
                    }
                    else if (written + frames < expected - Rate / 25)
                    {
                        long missing = expected - Rate / 100 - (written + frames);
                        if (!got || frames == 0)
                        {
                            for (long i = 0; i < missing * 2; i++) pending.Add(0f);
                            frames = pending.Count / 2;
                        }
                    }
                    if (frames > 0)
                    {
                        int bytes = frames * 8;
                        if (outBuf.Length < bytes) outBuf = new byte[bytes];
                        float peak = 0;
                        for (int i = 0; i < frames * 2; i++)
                        {
                            float v = pending[i];
                            float a = v < 0 ? -v : v;
                            if (a > peak) peak = a;
                        }
                        Level = Math.Max(peak, Level * 0.85f);
                        Buffer.BlockCopy(pending.ToArray(), 0, outBuf, 0, bytes);
                        pending.Clear();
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
                if (en != null) Marshal.ReleaseComObject(en);
            }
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
                    l *= gain;
                    r *= gain;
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
            thread.Join(1500);
        }
    }
}
