using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace Hindreel
{
    internal enum Mark { Off, Ready, Saving, Problem, Recording, RecPaused }

    internal enum Glyphs { Play, Pause, Folder, Trash, Plus, Chevron, Mic, Speaker, Muted, Check, Edit, Keyboard, Film, Clock }

    internal static class Icons
    {
        public static readonly Color Teal = Color.FromArgb(255, 0x52, 0x7C, 0x82);

        public static GraphicsPath Rounded(RectangleF r, float radius)
        {
            GraphicsPath p = new GraphicsPath();
            float d = Math.Min(radius * 2, Math.Min(r.Width, r.Height));
            if (d <= 0.5f) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        public static void Smooth(Graphics g)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        }

        public static Bitmap App(int size, Mark mark)
        {
            Bitmap b = new Bitmap(size, size, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(b))
            {
                Smooth(g);
                g.Clear(Color.Transparent);
                float s = size;
                using (GraphicsPath bg = Rounded(new RectangleF(0, 0, s, s), s * 0.22f))
                using (SolidBrush br = new SolidBrush(Theme.Charcoal))
                    g.FillPath(br, bg);
                DrawReel(g, new RectangleF(0, 0, s, s), mark);
            }
            return b;
        }

        public static void DrawReel(Graphics g, RectangleF box, Mark mark)
        {
            float s = Math.Min(box.Width, box.Height);
            float cx = box.X + box.Width / 2f, cy = box.Y + box.Height / 2f;
            Color arc = mark == Mark.Off ? Theme.Grey : Theme.Orange;
            Color dot = mark == Mark.Off ? Theme.Grey : mark == Mark.Problem ? Color.FromArgb(0xE3, 0x6A, 0x6A) : Teal;
            float stroke = Math.Max(1.4f, s * 0.085f);
            float r = s * 0.29f;
            RectangleF ring = new RectangleF(cx - r, cy - r, 2 * r, 2 * r);
            using (Pen pen = new Pen(arc, stroke))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Flat;
                g.DrawArc(pen, ring, -60, 290);
            }
            double end = -60 * Math.PI / 180.0;
            float ex = cx + r * (float)Math.Cos(end), ey = cy + r * (float)Math.Sin(end);
            float ah = s * 0.16f;
            PointF[] head =
            {
                new PointF(ex - ah * 0.9f, ey - ah * 0.15f),
                new PointF(ex + ah * 0.35f, ey - ah * 0.75f),
                new PointF(ex + ah * 0.45f, ey + ah * 0.6f)
            };
            using (SolidBrush br = new SolidBrush(arc)) g.FillPolygon(br, head);
            bool recMark = mark == Mark.Recording || mark == Mark.RecPaused;
            float d = s * (mark == Mark.Saving ? 0.26f : recMark ? 0.3f : 0.2f);
            if (recMark) dot = mark == Mark.Recording ? Color.FromArgb(0xE5, 0x48, 0x48) : Theme.Grey;
            using (SolidBrush br = new SolidBrush(mark == Mark.Saving ? Theme.Orange : dot))
                g.FillEllipse(br, cx - d / 2f, cy - d / 2f, d, d);
        }

        public static Icon MakeIcon(int size, Mark mark)
        {
            using (Bitmap bmp = App(size, mark))
            {
                IntPtr h = bmp.GetHicon();
                try
                {
                    using (Icon tmp = Icon.FromHandle(h)) return (Icon)tmp.Clone();
                }
                finally { Native.DestroyIcon(h); }
            }
        }

        public static void DrawClose(Graphics g, RectangleF r, Color c, float width)
        {
            float d = r.Width * 0.22f;
            float cx = r.X + r.Width / 2f, cy = r.Y + r.Height / 2f;
            using (Pen pen = new Pen(c, width))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                g.DrawLine(pen, cx - d, cy - d, cx + d, cy + d);
                g.DrawLine(pen, cx + d, cy - d, cx - d, cy + d);
            }
        }

        public static void Draw(Graphics g, Glyphs glyph, RectangleF r, Color c, float stroke)
        {
            Smooth(g);
            float s = Math.Min(r.Width, r.Height);
            float x = r.X + (r.Width - s) / 2f, y = r.Y + (r.Height - s) / 2f;
            using (Pen pen = new Pen(c, stroke))
            using (SolidBrush br = new SolidBrush(c))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                switch (glyph)
                {
                    case Glyphs.Play:
                        {
                            PointF[] t = { new PointF(x + s * 0.3f, y + s * 0.2f), new PointF(x + s * 0.8f, y + s * 0.5f), new PointF(x + s * 0.3f, y + s * 0.8f) };
                            using (GraphicsPath p = new GraphicsPath())
                            {
                                p.AddPolygon(t);
                                g.FillPath(br, p);
                                g.DrawPath(pen, p);
                            }
                            break;
                        }
                    case Glyphs.Pause:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.25f, y + s * 0.2f, s * 0.17f, s * 0.6f), s * 0.05f)) g.FillPath(br, p);
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.58f, y + s * 0.2f, s * 0.17f, s * 0.6f), s * 0.05f)) g.FillPath(br, p);
                        break;
                    case Glyphs.Folder:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddLine(x + s * 0.12f, y + s * 0.78f, x + s * 0.12f, y + s * 0.24f);
                            p.AddLine(x + s * 0.12f, y + s * 0.24f, x + s * 0.4f, y + s * 0.24f);
                            p.AddLine(x + s * 0.4f, y + s * 0.24f, x + s * 0.48f, y + s * 0.33f);
                            p.AddLine(x + s * 0.48f, y + s * 0.33f, x + s * 0.88f, y + s * 0.33f);
                            p.AddLine(x + s * 0.88f, y + s * 0.33f, x + s * 0.88f, y + s * 0.78f);
                            p.CloseFigure();
                            g.DrawPath(pen, p);
                        }
                        break;
                    case Glyphs.Trash:
                        g.DrawLine(pen, x + s * 0.18f, y + s * 0.27f, x + s * 0.82f, y + s * 0.27f);
                        g.DrawLine(pen, x + s * 0.4f, y + s * 0.15f, x + s * 0.6f, y + s * 0.15f);
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddLine(x + s * 0.27f, y + s * 0.27f, x + s * 0.32f, y + s * 0.85f);
                            p.AddLine(x + s * 0.32f, y + s * 0.85f, x + s * 0.68f, y + s * 0.85f);
                            p.AddLine(x + s * 0.68f, y + s * 0.85f, x + s * 0.73f, y + s * 0.27f);
                            g.DrawPath(pen, p);
                        }
                        break;
                    case Glyphs.Plus:
                        g.DrawLine(pen, x + s * 0.5f, y + s * 0.2f, x + s * 0.5f, y + s * 0.8f);
                        g.DrawLine(pen, x + s * 0.2f, y + s * 0.5f, x + s * 0.8f, y + s * 0.5f);
                        break;
                    case Glyphs.Chevron:
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.28f, y + s * 0.4f), new PointF(x + s * 0.5f, y + s * 0.62f), new PointF(x + s * 0.72f, y + s * 0.4f) });
                        break;
                    case Glyphs.Check:
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.2f, y + s * 0.52f), new PointF(x + s * 0.42f, y + s * 0.73f), new PointF(x + s * 0.8f, y + s * 0.3f) });
                        break;
                    case Glyphs.Mic:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.37f, y + s * 0.12f, s * 0.26f, s * 0.46f), s * 0.13f)) g.DrawPath(pen, p);
                        g.DrawArc(pen, x + s * 0.24f, y + s * 0.3f, s * 0.52f, s * 0.42f, 0, 180);
                        g.DrawLine(pen, x + s * 0.5f, y + s * 0.72f, x + s * 0.5f, y + s * 0.87f);
                        break;
                    case Glyphs.Speaker:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[]
                            {
                                new PointF(x + s * 0.14f, y + s * 0.38f), new PointF(x + s * 0.3f, y + s * 0.38f), new PointF(x + s * 0.5f, y + s * 0.2f),
                                new PointF(x + s * 0.5f, y + s * 0.8f), new PointF(x + s * 0.3f, y + s * 0.62f), new PointF(x + s * 0.14f, y + s * 0.62f)
                            });
                            g.DrawPath(pen, p);
                        }
                        g.DrawArc(pen, x + s * 0.48f, y + s * 0.32f, s * 0.2f, s * 0.36f, -60, 120);
                        g.DrawArc(pen, x + s * 0.5f, y + s * 0.2f, s * 0.36f, s * 0.6f, -60, 120);
                        break;
                    case Glyphs.Muted:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[]
                            {
                                new PointF(x + s * 0.1f, y + s * 0.38f), new PointF(x + s * 0.26f, y + s * 0.38f), new PointF(x + s * 0.46f, y + s * 0.2f),
                                new PointF(x + s * 0.46f, y + s * 0.8f), new PointF(x + s * 0.26f, y + s * 0.62f), new PointF(x + s * 0.1f, y + s * 0.62f)
                            });
                            g.DrawPath(pen, p);
                        }
                        g.DrawLine(pen, x + s * 0.62f, y + s * 0.38f, x + s * 0.86f, y + s * 0.62f);
                        g.DrawLine(pen, x + s * 0.86f, y + s * 0.38f, x + s * 0.62f, y + s * 0.62f);
                        break;
                    case Glyphs.Edit:
                        using (GraphicsPath p = new GraphicsPath())
                        {
                            p.AddPolygon(new[] { new PointF(x + s * 0.2f, y + s * 0.8f), new PointF(x + s * 0.24f, y + s * 0.62f), new PointF(x + s * 0.64f, y + s * 0.22f), new PointF(x + s * 0.78f, y + s * 0.36f), new PointF(x + s * 0.38f, y + s * 0.76f) });
                            g.DrawPath(pen, p);
                        }
                        g.DrawLine(pen, x + s * 0.56f, y + s * 0.3f, x + s * 0.7f, y + s * 0.44f);
                        break;
                    case Glyphs.Keyboard:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.1f, y + s * 0.26f, s * 0.8f, s * 0.48f), s * 0.08f)) g.DrawPath(pen, p);
                        g.DrawLine(pen, x + s * 0.32f, y + s * 0.6f, x + s * 0.68f, y + s * 0.6f);
                        break;
                    case Glyphs.Film:
                        using (GraphicsPath p = Rounded(new RectangleF(x + s * 0.14f, y + s * 0.2f, s * 0.72f, s * 0.6f), s * 0.1f)) g.DrawPath(pen, p);
                        {
                            PointF[] t = { new PointF(x + s * 0.43f, y + s * 0.37f), new PointF(x + s * 0.62f, y + s * 0.5f), new PointF(x + s * 0.43f, y + s * 0.63f) };
                            g.FillPolygon(br, t);
                        }
                        break;
                    case Glyphs.Clock:
                        g.DrawEllipse(pen, x + s * 0.15f, y + s * 0.15f, s * 0.7f, s * 0.7f);
                        g.DrawLines(pen, new[] { new PointF(x + s * 0.5f, y + s * 0.3f), new PointF(x + s * 0.5f, y + s * 0.5f), new PointF(x + s * 0.64f, y + s * 0.6f) });
                        break;
                }
            }
        }
    }
}
