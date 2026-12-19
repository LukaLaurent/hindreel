using System;
using System.Collections.Generic;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class HotkeySpec
    {
        public Keys Key;
        public bool Ctrl, Alt, Shift, Win;

        public bool IsEmpty { get { return Key == Keys.None; } }

        public HotkeySpec Clone() { return (HotkeySpec)MemberwiseClone(); }

        public uint Modifiers
        {
            get
            {
                uint m = 0;
                if (Ctrl) m |= Native.MOD_CONTROL;
                if (Alt) m |= Native.MOD_ALT;
                if (Shift) m |= Native.MOD_SHIFT;
                if (Win) m |= Native.MOD_WIN;
                return m;
            }
        }

        public string Serialize()
        {
            if (IsEmpty) return "";
            List<string> parts = new List<string>();
            if (Ctrl) parts.Add("Ctrl");
            if (Alt) parts.Add("Alt");
            if (Shift) parts.Add("Shift");
            if (Win) parts.Add("Win");
            parts.Add(Key.ToString());
            return string.Join("+", parts.ToArray());
        }

        public static HotkeySpec Parse(string text)
        {
            HotkeySpec h = new HotkeySpec();
            if (string.IsNullOrEmpty(text)) return h;
            foreach (string raw in text.Split('+'))
            {
                string part = raw.Trim();
                switch (part.ToLowerInvariant())
                {
                    case "ctrl": h.Ctrl = true; break;
                    case "alt": h.Alt = true; break;
                    case "shift": h.Shift = true; break;
                    case "win": h.Win = true; break;
                    default:
                        Keys k;
                        if (Enum.TryParse(part, true, out k)) h.Key = k;
                        break;
                }
            }
            return h;
        }

        public string Display()
        {
            if (IsEmpty) return L.T("none");
            List<string> parts = new List<string>();
            if (Ctrl) parts.Add("Ctrl");
            if (Alt) parts.Add("Alt");
            if (Shift) parts.Add(L.T("keyShift"));
            if (Win) parts.Add("Win");
            parts.Add(KeyName(Key));
            return string.Join("\u00A0+\u00A0", parts.ToArray()).Replace(' ', '\u00A0');
        }

        public static string KeyName(Keys k)
        {
            if (k >= Keys.D0 && k <= Keys.D9) return ((int)(k - Keys.D0)).ToString();
            if (k >= Keys.NumPad0 && k <= Keys.NumPad9) return "Num " + (int)(k - Keys.NumPad0);
            switch (k)
            {
                case Keys.Space: return L.T("keySpace");
                case Keys.Return: return "Enter";
                case Keys.PageUp: return "Page Up";
                case Keys.PageDown: return "Page Down";
                case Keys.Escape: return "Esc";
                case Keys.Back: return "Backspace";
                case Keys.Delete: return "Del";
                case Keys.Insert: return "Ins";
                case Keys.Oemcomma: return ",";
                case Keys.OemPeriod: return ".";
                case Keys.OemMinus: return "-";
                case Keys.Oemplus: return "=";
                case Keys.Multiply: return "Num *";
                case Keys.Add: return "Num +";
                case Keys.Subtract: return "Num -";
                case Keys.Divide: return "Num /";
                case Keys.Scroll: return "Scroll Lock";
                case Keys.Pause: return "Pause";
                default: return k.ToString();
            }
        }
    }


    internal sealed class HotkeyWindow : NativeWindow, IDisposable
    {
        private readonly List<int> ids = new List<int>();
        public event Action<int> Pressed;

        public HotkeyWindow()
        {
            CreateHandle(new CreateParams());
        }

        public bool Register(int id, HotkeySpec h)
        {
            if (h == null || h.IsEmpty) return true;
            bool ok = Native.RegisterHotKey(Handle, id, h.Modifiers | Native.MOD_NOREPEAT, (uint)h.Key);
            if (ok) ids.Add(id);
            return ok;
        }

        public void Clear()
        {
            foreach (int id in ids) Native.UnregisterHotKey(Handle, id);
            ids.Clear();
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == Native.WM_HOTKEY)
            {
                Action<int> a = Pressed;
                if (a != null)
                {
                    try { a(m.WParam.ToInt32()); }
                    catch (Exception ex) { Log.Error("Shortcut: " + ex); }
                }
                return;
            }
            base.WndProc(ref m);
        }

        public void Dispose()
        {
            Clear();
            DestroyHandle();
        }
    }
}
