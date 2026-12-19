using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Hindreel
{
    internal sealed class ScreenInfo
    {
        public int Adapter, Output;
        public string Device;
        public string AdapterName;
        public int VendorId;
        public RECT Bounds;
        public bool Primary;

        public int Width { get { return Bounds.Width; } }
        public int Height { get { return Bounds.Height; } }
    }

    internal static class Screens
    {
        [DllImport("dxgi.dll")] private static extern int CreateDXGIFactory1(ref Guid iid, out IntPtr factory);

        [UnmanagedFunctionPointer(CallingConvention.StdCall)] private delegate int EnumFn(IntPtr self, uint index, out IntPtr result);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)] private delegate int DescFn(IntPtr self, IntPtr desc);

        private static T Slot<T>(IntPtr obj, int index) where T : class
        {
            IntPtr vtable = Marshal.ReadIntPtr(obj);
            IntPtr fn = Marshal.ReadIntPtr(vtable, index * IntPtr.Size);
            return Marshal.GetDelegateForFunctionPointer(fn, typeof(T)) as T;
        }

        public static List<ScreenInfo> List()
        {
            List<ScreenInfo> list = new List<ScreenInfo>();
            IntPtr factory = IntPtr.Zero;
            try
            {
                Guid iid = new Guid("770AAE78-F26F-4DBA-A829-253C83D1B387");
                if (CreateDXGIFactory1(ref iid, out factory) != 0) return list;
                EnumFn enumAdapters = Slot<EnumFn>(factory, 12);
                for (uint a = 0; a < 16; a++)
                {
                    IntPtr adapter;
                    if (enumAdapters(factory, a, out adapter) != 0) break;
                    try
                    {
                        IntPtr ad = Marshal.AllocHGlobal(512);
                        string adapterName = "";
                        int vendor = 0;
                        try
                        {
                            if (Slot<DescFn>(adapter, 8)(adapter, ad) == 0)
                            {
                                adapterName = Marshal.PtrToStringUni(ad, 128).TrimEnd('\0');
                                vendor = Marshal.ReadInt32(ad, 256);
                            }
                        }
                        finally { Marshal.FreeHGlobal(ad); }
                        EnumFn enumOutputs = Slot<EnumFn>(adapter, 7);
                        for (uint o = 0; o < 16; o++)
                        {
                            IntPtr output;
                            if (enumOutputs(adapter, o, out output) != 0) break;
                            IntPtr od = Marshal.AllocHGlobal(256);
                            try
                            {
                                if (Slot<DescFn>(output, 7)(output, od) != 0) continue;
                                ScreenInfo s = new ScreenInfo();
                                s.Adapter = (int)a;
                                s.Output = (int)o;
                                s.Device = Marshal.PtrToStringUni(od, 32).TrimEnd('\0');
                                s.Bounds.Left = Marshal.ReadInt32(od, 64);
                                s.Bounds.Top = Marshal.ReadInt32(od, 68);
                                s.Bounds.Right = Marshal.ReadInt32(od, 72);
                                s.Bounds.Bottom = Marshal.ReadInt32(od, 76);
                                bool attached = Marshal.ReadInt32(od, 80) != 0;
                                s.AdapterName = adapterName;
                                s.VendorId = vendor;
                                s.Primary = s.Bounds.Left == 0 && s.Bounds.Top == 0;
                                if (attached) list.Add(s);
                            }
                            finally
                            {
                                Marshal.FreeHGlobal(od);
                                Marshal.Release(output);
                            }
                        }
                    }
                    finally { Marshal.Release(adapter); }
                }
            }
            catch (Exception ex) { Log.Warn("Screens: " + ex.Message); }
            finally { if (factory != IntPtr.Zero) Marshal.Release(factory); }
            list.Sort(delegate(ScreenInfo x, ScreenInfo y)
            {
                if (x.Primary != y.Primary) return x.Primary ? -1 : 1;
                int c = x.Bounds.Left.CompareTo(y.Bounds.Left);
                return c != 0 ? c : x.Bounds.Top.CompareTo(y.Bounds.Top);
            });
            return list;
        }

        public static ScreenInfo Find(List<ScreenInfo> list, string device)
        {
            if (list.Count == 0) return null;
            if (!string.IsNullOrEmpty(device))
                foreach (ScreenInfo s in list) if (string.Equals(s.Device, device, StringComparison.OrdinalIgnoreCase)) return s;
            return list[0];
        }

        public static string Label(ScreenInfo s, int index)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append(L.F("screenN", index + 1)).Append("  ").Append(s.Width).Append(" x ").Append(s.Height);
            if (s.Primary) sb.Append("  ").Append(L.T("screenMain"));
            return sb.ToString();
        }

        public static string Vendor(int id)
        {
            switch (id)
            {
                case 0x10DE: return "nvidia";
                case 0x1002: case 0x1022: return "amd";
                case 0x8086: return "intel";
                default: return "";
            }
        }
    }
}
