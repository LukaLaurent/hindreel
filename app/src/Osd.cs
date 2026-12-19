using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class Osd : Form
    {
        private readonly Timer timer = new Timer();
        private Bitmap frame;
        private POINT at;
        private int alpha, hold;
        private bool fadingIn;

        public Osd()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            timer.Interval = 15;
            timer.Tick += Step;
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ExStyle |= 0x80000 | 0x80 | 0x8000000 | 0x20 | 0x8;
                return cp;
            }
        }

        protected override bool ShowWithoutActivation { get { return true; } }

        public void Flash(string text, bool ok, MonitorInfo m)
        {
            if (m == null) return;
            float sc = m.Dpi / 96f;
            if (frame != null) frame.Dispose();
            frame = Render(text, ok, sc);
            at.X = m.Work.Left + (m.Work.Width - frame.Width) / 2;
            at.Y = m.Work.Bottom - frame.Height - (int)(48 * sc);
            if (!IsHandleCreated) { CreateHandle(); try { Native.SetWindowDisplayAffinity(Handle, 0x11); } catch { } }
            alpha = fadingIn ? alpha : 0;
            fadingIn = true;
            hold = 1600;
            Push();
            Native.SetWindowPos(Handle, new IntPtr(-1), at.X, at.Y, frame.Width, frame.Height, 0x0010 | 0x0040);
            timer.Start();
        }

        private void Step(object sender, EventArgs e)
        {
            if (fadingIn)
            {
                alpha = Math.Min(255, alpha + 45);
                if (alpha >= 255) fadingIn = false;
                Push();
                return;
            }
            if (hold > 0) { hold -= timer.Interval; return; }
            alpha -= 18;
            if (alpha <= 0)
            {
                alpha = 0;
                timer.Stop();
                Native.ShowWindow(Handle, 0);
                return;
            }
            Push();
        }

        private void Push()
        {
            if (frame == null) return;
            IntPtr screen = Native.GetDC(IntPtr.Zero);
            IntPtr mem = Native.CreateCompatibleDC(screen);
            IntPtr bmp = frame.GetHbitmap(Color.FromArgb(0));
            IntPtr old = Native.SelectObject(mem, bmp);
            try
            {
                SIZE size = new SIZE();
                size.Cx = frame.Width;
                size.Cy = frame.Height;
                POINT src = new POINT();
                POINT pos = at;
                BLENDFUNCTION blend = new BLENDFUNCTION();
                blend.SourceConstantAlpha = (byte)Math.Max(0, Math.Min(255, alpha));
                blend.AlphaFormat = 1;
                Native.UpdateLayeredWindow(Handle, screen, ref pos, ref size, mem, ref src, 0, ref blend, 2);
            }
            finally
            {
                Native.SelectObject(mem, old);
                Native.DeleteObject(bmp);
                Native.DeleteDC(mem);
                Native.ReleaseDC(IntPtr.Zero, screen);
            }
        }

        public static Bitmap Render(string text, bool ok, float sc)
        {
            Palette p = Theme.P;
            Font f = Fonts.Strong(16f * sc);
            SizeF ts;
            using (Bitmap probe = new Bitmap(1, 1))
            using (Graphics pg = Graphics.FromImage(probe))
            {
                pg.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                ts = pg.MeasureString(text, f, PointF.Empty, StringFormat.GenericTypographic);
            }
            int shadow = (int)(20 * sc);
            int h = (int)(56 * sc);
            int icon = (int)(34 * sc);
            int padL = (int)(11 * sc), gap = (int)(12 * sc), padR = (int)(24 * sc);
            int w = padL + icon + gap + (int)Math.Ceiling(ts.Width) + padR;
            Bitmap b = new Bitmap(w + 2 * shadow, h + 2 * shadow, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(b))
            {
                g.Clear(Color.Transparent);
                Icons.Smooth(g);
                RectangleF pill = new RectangleF(shadow, shadow, w, h);
                int layers = 10;
                for (int i = layers; i >= 1; i--)
                {
                    float grow = shadow * i / (float)layers;
                    RectangleF r = RectangleF.Inflate(pill, grow * 0.8f, grow * 0.8f);
                    r.Offset(0, 4 * sc);
                    int a = (int)((p.Dark ? 26 : 13) * (1f - (i - 1) / (float)layers));
                    using (GraphicsPath path = Icons.Rounded(r, r.Height / 2f))
                    using (SolidBrush br = new SolidBrush(Color.FromArgb(a, 0, 0, 0)))
                        g.FillPath(br, path);
                }
                using (GraphicsPath path = Icons.Rounded(pill, h / 2f))
                using (SolidBrush br = new SolidBrush(p.Surface))
                using (Pen pen = new Pen(p.Border, Math.Max(1f, sc)))
                {
                    g.FillPath(br, path);
                    g.DrawPath(pen, path);
                }
                RectangleF dot = new RectangleF(pill.X + padL, pill.Y + (h - icon) / 2f, icon, icon);
                Color circle = ok ? p.Orange : p.Danger;
                using (SolidBrush br = new SolidBrush(circle)) g.FillEllipse(br, dot);
                float ls = icon * 0.56f;
                RectangleF gl = new RectangleF(dot.X + (icon - ls) / 2f, dot.Y + (icon - ls) / 2f, ls, ls);
                if (ok) Icons.Draw(g, Glyphs.Check, gl, p.OnOrange, 2.4f * sc);
                else Icons.DrawClose(g, gl, Color.White, 2.4f * sc);
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                using (SolidBrush br = new SolidBrush(p.Text))
                    g.DrawString(text, f, br, dot.Right + gap, pill.Y + (h - ts.Height) / 2f, StringFormat.GenericTypographic);
            }
            return b;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                timer.Dispose();
                if (frame != null) frame.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}

namespace Hindreel
{
    internal static class Chime
    {
        private static System.Media.SoundPlayer ok, bad;

        public static void Play(bool success)
        {
            try
            {
                if (ok == null)
                {
                    ok = Make(new[] { 784.0, 1175.0 }, new[] { 0.0, 0.07 });
                    bad = Make(new[] { 392.0, 311.0 }, new[] { 0.0, 0.12 });
                }
                (success ? ok : bad).Play();
            }
            catch { }
        }

        private static System.Media.SoundPlayer Make(double[] notes, double[] starts)
        {
            int rate = 44100, n = (int)(rate * 0.45);
            System.IO.MemoryStream ms = new System.IO.MemoryStream();
            System.IO.BinaryWriter w = new System.IO.BinaryWriter(ms);
            w.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
            w.Write(36 + n * 2);
            w.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));
            w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16);
            w.Write(System.Text.Encoding.ASCII.GetBytes("data"));
            w.Write(n * 2);
            for (int i = 0; i < n; i++)
            {
                double t = (double)i / rate, v = 0;
                for (int k = 0; k < notes.Length; k++)
                {
                    double tt = t - starts[k];
                    if (tt < 0) continue;
                    double env = Math.Min(1, tt / 0.006) * Math.Exp(-tt * 9);
                    v += Math.Sin(2 * Math.PI * notes[k] * tt) * env * 0.22 + Math.Sin(4 * Math.PI * notes[k] * tt) * env * 0.04;
                }
                w.Write((short)Math.Max(-32767, Math.Min(32767, v * 32767)));
            }
            ms.Position = 0;
            System.Media.SoundPlayer p = new System.Media.SoundPlayer(ms);
            p.Load();
            return p;
        }
    }
}
