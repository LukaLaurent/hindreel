using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class TextField : Painted
    {
        private readonly TextBox box;
        public event EventHandler Changed;

        public TextField(float sc, string value, int width) : base(sc)
        {
            Cursor = Cursors.IBeam;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Size = new Size(width, D(40));
            box = new TextBox();
            box.BorderStyle = BorderStyle.None;
            box.Font = Fonts.Body(14f * sc);
            box.Text = value;
            box.MaxLength = 40;
            box.BackColor = Theme.P.Surface2;
            box.ForeColor = Theme.P.Text;
            box.Bounds = new Rectangle(D(14), (Height - box.PreferredHeight) / 2, Width - D(28), box.PreferredHeight);
            box.TextChanged += delegate { EventHandler h = Changed; if (h != null) h(this, EventArgs.Empty); };
            box.GotFocus += delegate { Invalidate(); };
            box.LostFocus += delegate { Invalidate(); };
            Controls.Add(box);
        }

        public string Value { get { return box.Text; } set { box.Text = value; } }

        public bool Digits
        {
            set { if (value) box.KeyPress += delegate(object s, KeyPressEventArgs e) { if (!char.IsDigit(e.KeyChar) && !char.IsControl(e.KeyChar)) e.Handled = true; }; }
        }

        public void FocusBox() { box.Focus(); box.SelectAll(); }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            box.Focus();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            bool on = box.Focused;
            RectangleF r = new RectangleF(Sc, Sc, Width - 2 * Sc - 1, Height - 2 * Sc - 1);
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(p.Surface2))
            using (Pen pen = new Pen(on ? p.Orange : p.Border, on ? 1.6f * Sc : Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
        }
    }

    internal sealed class ProgressLine : Painted
    {
        private double value;

        public ProgressLine(float sc, int width) : base(sc)
        {
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Cursor = Cursors.Default;
            Size = new Size(width, D(6));
        }

        public double Value
        {
            get { return value; }
            set { this.value = Math.Max(0, Math.Min(1, value)); Invalidate(); }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            using (GraphicsPath path = Icons.Rounded(r, r.Height / 2f))
            using (SolidBrush br = new SolidBrush(p.Track))
                g.FillPath(br, path);
            if (value > 0)
            {
                RectangleF f = new RectangleF(0, 0, Math.Max(r.Height, (float)(r.Width * value)), r.Height);
                using (GraphicsPath path = Icons.Rounded(f, r.Height / 2f))
                using (SolidBrush br = new SolidBrush(p.Orange))
                    g.FillPath(br, path);
            }
        }
    }

    internal sealed class KeyBox : Painted
    {
        private HotkeySpec value;
        private string temp;
        public event EventHandler Changed;
        public event Action<bool> Recording;

        public KeyBox(float sc, HotkeySpec value) : base(sc)
        {
            this.value = value == null ? new HotkeySpec() : value.Clone();
            Size = new Size(D(176), D(40));
            TabStop = true;
        }

        public HotkeySpec Value
        {
            get { return value.Clone(); }
            set { this.value = value == null ? new HotkeySpec() : value.Clone(); Invalidate(); }
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (!Focused) Focus();
        }

        protected override void OnGotFocus(EventArgs e)
        {
            temp = L.T("recording");
            RaiseRecording(true);
            base.OnGotFocus(e);
        }

        protected override void OnLostFocus(EventArgs e)
        {
            temp = null;
            RaiseRecording(false);
            base.OnLostFocus(e);
        }

        private void RaiseRecording(bool on)
        {
            Action<bool> h = Recording;
            if (h != null) h(on);
        }

        protected override bool IsInputKey(Keys keyData) { return true; }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (!Focused) return base.ProcessCmdKey(ref msg, keyData);
            Keys key = keyData & Keys.KeyCode;
            Keys mods = keyData & Keys.Modifiers;
            if (key == Keys.Tab && mods == Keys.None) return base.ProcessCmdKey(ref msg, keyData);
            Record(key, mods);
            return true;
        }

        private void Record(Keys key, Keys mods)
        {
            bool win = (Native.GetKeyState(0x5B) & 0x8000) != 0 || (Native.GetKeyState(0x5C) & 0x8000) != 0;
            bool modifierOnly = key == Keys.ControlKey || key == Keys.ShiftKey || key == Keys.Menu || key == Keys.LWin || key == Keys.RWin || key == Keys.None;
            if (modifierOnly)
            {
                string t = "";
                if ((mods & Keys.Control) != 0) t += "Ctrl + ";
                if ((mods & Keys.Alt) != 0) t += "Alt + ";
                if ((mods & Keys.Shift) != 0) t += L.T("keyShift") + " + ";
                if (win) t += "Win + ";
                temp = t.Length > 0 ? t + "..." : L.T("recording");
                Invalidate();
                return;
            }
            if (mods == Keys.None && !win)
            {
                if (key == Keys.Escape) { Done(); return; }
                if (key == Keys.Back || key == Keys.Delete) { Commit(new HotkeySpec()); return; }
                bool fkey = key >= Keys.F1 && key <= Keys.F24;
                if (!fkey && key != Keys.Pause && key != Keys.Scroll)
                {
                    temp = L.T("addModifier");
                    Invalidate();
                    return;
                }
            }
            HotkeySpec h = new HotkeySpec();
            h.Key = key;
            h.Ctrl = (mods & Keys.Control) != 0;
            h.Alt = (mods & Keys.Alt) != 0;
            h.Shift = (mods & Keys.Shift) != 0;
            h.Win = win;
            Commit(h);
        }

        private void Commit(HotkeySpec h)
        {
            value = h;
            temp = null;
            Invalidate();
            EventHandler ev = Changed;
            if (ev != null) ev(this, EventArgs.Empty);
            Done();
        }

        private void Done()
        {
            Form f = FindForm();
            if (f != null && f.ActiveControl == this) f.ActiveControl = null;
            temp = null;
            Invalidate();
        }

        protected override void OnKeyUp(KeyEventArgs e)
        {
            base.OnKeyUp(e);
            if (Focused && temp != null && (temp.EndsWith("...") || temp == L.T("addModifier")) && Control.ModifierKeys == Keys.None)
            {
                temp = L.T("recording");
                Invalidate();
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(Sc, Sc, Width - 2 * Sc - 1, Height - 2 * Sc - 1);
            bool rec = Focused;
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(rec ? p.OrangeSoft : (Hover ? p.HoverFill : p.Surface2)))
            using (Pen pen = new Pen(rec ? p.Orange : p.Border, rec ? 1.6f * Sc : Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            string text = rec && temp != null ? temp : value.Display();
            Color c = rec ? p.Text : (value.IsEmpty ? p.Faint : p.Text);
            TextRenderer.DrawText(g, text, Fonts.Strong(13.5f * Sc), ClientRectangle, c,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
        }
    }

    internal sealed class MenuRenderer : ToolStripProfessionalRenderer
    {
        public MenuRenderer() : base(new MenuColors()) { RoundedEdges = false; }

        protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e)
        {
            Palette p = Theme.P;
            e.TextColor = e.Item.Enabled ? p.Text : p.Muted;
            base.OnRenderItemText(e);
        }
    }
    internal sealed class MenuColors : ProfessionalColorTable
    {
        private static Palette P { get { return Theme.P; } }
        public override Color MenuItemSelected { get { return P.HoverFill; } }
        public override Color MenuItemBorder { get { return P.HoverFill; } }
        public override Color MenuBorder { get { return P.Border; } }
        public override Color ToolStripDropDownBackground { get { return P.Surface; } }
        public override Color ImageMarginGradientBegin { get { return P.Surface; } }
        public override Color ImageMarginGradientMiddle { get { return P.Surface; } }
        public override Color ImageMarginGradientEnd { get { return P.Surface; } }
        public override Color SeparatorDark { get { return P.Border; } }
        public override Color SeparatorLight { get { return P.Surface; } }
    }

    internal sealed class Choice : Painted
    {
        private readonly string[] items;
        private int selected;
        public event EventHandler Changed;

        public Choice(float sc, string[] items, int selected, int width) : base(sc)
        {
            this.items = items;
            this.selected = Math.Max(0, Math.Min(items.Length - 1, selected));
            int w = width;
            Font f = Fonts.Body(14f * sc);
            foreach (string s in items) w = Math.Max(w, TextRenderer.MeasureText(s, f).Width + D(64));
            Size = new Size(Math.Min(w, D(360)), D(38));
        }

        public int SelectedIndex { get { return selected; } }

        protected override void OnClick(EventArgs e)
        {
            base.OnClick(e);
            Open();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter || e.KeyCode == Keys.Down) { Open(); e.Handled = true; }
            base.OnKeyDown(e);
        }

        private void Open()
        {
            ContextMenuStrip m = new ContextMenuStrip();
            m.ShowImageMargin = false;
            m.ShowCheckMargin = false;
            m.Renderer = new MenuRenderer();
            m.BackColor = Theme.P.Surface;
            m.Font = Fonts.Body(14f * Sc);
            m.Padding = new Padding(2, 4, 2, 4);
            for (int i = 0; i < items.Length; i++)
            {
                int index = i;
                ToolStripMenuItem it = new ToolStripMenuItem(items[i], null, delegate { Select(index); });
                if (i == selected) it.Font = Fonts.Strong(14f * Sc);
                it.Padding = new Padding(D(6), D(5), D(6), D(5));
                m.Items.Add(it);
            }
            m.MinimumSize = new Size(Width, 0);
            m.Closed += delegate { BeginInvoke((Action)m.Dispose); };
            m.Show(this, new Point(0, Height + D(4)));
        }

        private void Select(int i)
        {
            if (i == selected) return;
            selected = i;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath path = Icons.Rounded(r, 10 * Sc))
            using (SolidBrush br = new SolidBrush(Hover ? p.HoverFill : p.Surface2))
            using (Pen pen = new Pen(p.Border, Math.Max(1f, Sc)))
            {
                g.FillPath(br, path);
                g.DrawPath(pen, path);
            }
            Rectangle tr = new Rectangle(D(14), 0, Width - D(48), Height);
            TextRenderer.DrawText(g, items.Length > 0 ? items[selected] : "", Fonts.Body(14f * Sc), tr, p.Text,
                TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
            Icons.Draw(g, Glyphs.Chevron, new RectangleF(Width - D(34), (Height - D(20)) / 2f, D(20), D(20)), p.Muted, 1.8f * Sc);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 10 * Sc);
        }
    }

    internal sealed class Slider : Painted
    {
        private readonly int min, max, step;
        private int value;
        private bool dragging;
        public event EventHandler Changed;
        public event EventHandler Committed;

        public Slider(float sc, int min, int max, int step, int value, int width) : base(sc)
        {
            this.min = min;
            this.max = max;
            this.step = Math.Max(1, step);
            this.value = Clamp(value);
            Size = new Size(width, D(38));
        }

        public int Value { get { return value; } }

        private int Clamp(int v)
        {
            v = (int)Math.Round((double)v / step) * step;
            return Math.Max(min, Math.Min(max, v));
        }

        private int LabelWidth { get { return D(58); } }
        private float TrackLeft { get { return D(10); } }
        private float TrackRight { get { return Width - LabelWidth - D(10); } }

        private float KnobX { get { return TrackLeft + (TrackRight - TrackLeft) * (value - min) / (float)(max - min); } }

        private void SetFrom(int x)
        {
            float t = (x - TrackLeft) / Math.Max(1f, TrackRight - TrackLeft);
            Set(Clamp(min + (int)Math.Round(t * (max - min))));
        }

        private void Set(int v)
        {
            if (v == value) return;
            value = v;
            Invalidate();
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        private void Commit()
        {
            EventHandler h = Committed;
            if (h != null) h(this, EventArgs.Empty);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (!Enabled || e.Button != MouseButtons.Left) return;
            Focus();
            dragging = true;
            Capture = true;
            SetFrom(e.X);
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if (dragging) SetFrom(e.X);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            if (!dragging) return;
            dragging = false;
            Capture = false;
            Commit();
        }

        protected override bool IsInputKey(Keys keyData)
        {
            return keyData == Keys.Left || keyData == Keys.Right || base.IsInputKey(keyData);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            int v = value;
            if (e.KeyCode == Keys.Left || e.KeyCode == Keys.Down) v -= step;
            else if (e.KeyCode == Keys.Right || e.KeyCode == Keys.Up) v += step;
            else if (e.KeyCode == Keys.Home) v = min;
            else if (e.KeyCode == Keys.End) v = max;
            else { base.OnKeyDown(e); return; }
            Set(Clamp(v));
            Commit();
            e.Handled = true;
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            float cy = Height / 2f, th = 6 * Sc;
            Color fill = Enabled ? (Hover || dragging ? p.OrangeHover : p.Orange) : p.Faint;
            using (GraphicsPath track = Icons.Rounded(new RectangleF(TrackLeft, cy - th / 2, TrackRight - TrackLeft, th), th / 2))
            using (SolidBrush br = new SolidBrush(p.Track))
                g.FillPath(br, track);
            float kx = KnobX;
            if (kx - TrackLeft > 1)
                using (GraphicsPath done = Icons.Rounded(new RectangleF(TrackLeft, cy - th / 2, kx - TrackLeft, th), th / 2))
                using (SolidBrush br = new SolidBrush(fill))
                    g.FillPath(br, done);
            float kr = (dragging ? 10 : 9) * Sc;
            using (SolidBrush br = new SolidBrush(fill))
                g.FillEllipse(br, kx - kr, cy - kr, kr * 2, kr * 2);
            using (SolidBrush br = new SolidBrush(Theme.Charcoal))
                g.FillEllipse(br, kx - kr * 0.42f, cy - kr * 0.42f, kr * 0.84f, kr * 0.84f);
            if (ShowRing)
                using (Pen pen = new Pen(Color.FromArgb(110, p.Orange), 2f * Sc))
                    g.DrawEllipse(pen, kx - kr - 3 * Sc, cy - kr - 3 * Sc, (kr + 3 * Sc) * 2, (kr + 3 * Sc) * 2);
            Rectangle lr = new Rectangle(Width - LabelWidth, 0, LabelWidth, Height);
            TextRenderer.DrawText(g, value + " %", Fonts.Strong(13.5f * Sc), lr, Enabled ? p.Text : p.Faint,
                TextFormatFlags.Right | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
        }
    }

    internal sealed class IconButton : Painted
    {
        private Glyphs glyph;
        private bool active;
        private readonly bool danger;

        public Glyphs Glyph { get { return glyph; } set { glyph = value; Invalidate(); } }
        public bool Active { get { return active; } set { active = value; Invalidate(); } }

        public IconButton(float sc, Glyphs glyph, string tip, bool danger, EventHandler click) : base(sc)
        {
            this.glyph = glyph;
            this.danger = danger;
            Size = new Size(D(36), D(36));
            AccessibleName = tip;
            if (click != null) Click += click;
            if (!string.IsNullOrEmpty(tip))
            {
                ToolTip t = new ToolTip();
                t.SetToolTip(this, tip);
                Disposed += delegate { t.Dispose(); };
            }
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) { OnClick(EventArgs.Empty); e.Handled = true; }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            RectangleF r = new RectangleF(0, 0, Width - 1, Height - 1);
            if (Hover || active)
                using (GraphicsPath path = Icons.Rounded(r, 9 * Sc))
                using (SolidBrush br = new SolidBrush(active ? p.OrangeSoft : p.HoverFill))
                    g.FillPath(br, path);
            Color c = active ? p.Text : Hover ? (danger ? p.Danger : p.Text) : p.Muted;
            float s = D(20);
            Icons.Draw(g, glyph, new RectangleF((Width - s) / 2f, (Height - s) / 2f, s, s), c, 1.7f * Sc);
            if (ShowRing) Ring(g, RectangleF.Inflate(r, -1, -1), 9 * Sc);
        }
    }
}
