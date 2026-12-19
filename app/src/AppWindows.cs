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
