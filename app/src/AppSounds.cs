using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class AppSoundItem
    {
        public string Exe;
        public string Name;
        public bool Playing;
        public int Volume = 100;
        public bool Muted;
    }

    internal static class AppSounds
    {
        public static string Hint(Settings c)
        {
            if (!AppAudio.Supported) return L.T("appSoundsNeeds");
            List<string> parts = new List<string>();
            foreach (AppVolume v in c.AppVolumes)
            {
                if (v.Muted) parts.Add(L.F("appIsMuted", v.Name));
                else if (v.Volume != 100) parts.Add(v.Name + " " + v.Volume + " %");
            }
            return parts.Count == 0 ? L.T("appSoundsAll") : string.Join(", ", parts.ToArray());
        }

        private static List<AppSoundItem> Items(Settings c)
        {
            Dictionary<string, AppSoundItem> map = new Dictionary<string, AppSoundItem>();
            foreach (AppSession s in AppAudio.Sessions())
            {
                string k = AppAudio.Key(s.Exe);
                AppSoundItem it;
                if (!map.TryGetValue(k, out it))
                {
                    it = new AppSoundItem();
                    it.Exe = s.Exe;
                    it.Name = s.Name;
                    map[k] = it;
                }
                if (s.Playing) it.Playing = true;
            }
            foreach (AppVolume v in c.AppVolumes)
            {
                string k = AppAudio.Key(v.Exe);
                AppSoundItem it;
                if (!map.TryGetValue(k, out it))
                {
                    it = new AppSoundItem();
                    it.Exe = v.Exe;
                    it.Name = v.Name;
                    map[k] = it;
                }
                it.Volume = v.Volume;
                it.Muted = v.Muted;
            }
            List<AppSoundItem> list = new List<AppSoundItem>(map.Values);
            list.Sort(delegate(AppSoundItem a, AppSoundItem b) { return string.Compare(a.Name, b.Name, StringComparison.CurrentCultureIgnoreCase); });
            return list;
        }

        public static void Show(IWin32Window owner, float sc, TrayApp app)
        {
            using (Form f = Build(sc, app, Items(app.Cfg))) f.ShowDialog(owner);
        }

        public static Form Build(float sc, TrayApp app, List<AppSoundItem> items)
        {
            Func<float, int> D = delegate(float v) { return (int)Math.Round(v * sc); };
            Palette p = Theme.P;
            Form f = new DialogShell();
            f.Text = "Hindreel";
            f.BackColor = p.Bg;
            f.Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            int w = D(560), pad = D(26);
            Label t = Ui.Text(L.T("appSounds"), Fonts.Head(19f * sc), p.Text, p.Bg);
            t.Location = new Point(pad, D(24));
            t.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(t);
            Label b = Ui.Text(L.T("appSoundsText"), Fonts.Body(14f * sc), p.Muted, p.Bg);
            b.Location = new Point(pad, t.Top + t.PreferredHeight + D(10));
            b.MaximumSize = new Size(w - 2 * pad, 0);
            f.Controls.Add(b);
            int y = b.Top + b.PreferredHeight + D(18);
            Action<bool> apply = delegate(bool save)
            {
                if (app == null) return;
                List<AppVolume> list = new List<AppVolume>();
                foreach (AppSoundItem it in items)
                    if (it.Muted || it.Volume != 100)
                    {
                        AppVolume v = new AppVolume();
                        v.Exe = it.Exe;
                        v.Name = it.Name;
                        v.Volume = it.Volume;
                        v.Muted = it.Muted;
                        list.Add(v);
                    }
                app.Cfg.AppVolumes = list;
                app.Rec.SetAppGains(app.Cfg.AppGains);
                if (!save) return;
                app.Cfg.Save();
                Log.Info("App sounds: " + (list.Count == 0 ? "all normal" : AppSounds.Hint(app.Cfg)));
            };
            if (items.Count == 0)
            {
                Card empty = new Card(sc);
                Label e = Ui.Text(L.T("appSoundsEmpty"), Fonts.Body(13.5f * sc), p.Muted, p.Surface);
                e.MaximumSize = new Size(w - 2 * pad - D(40), 0);
                e.Location = new Point(D(20), D(18));
                empty.Bounds = new Rectangle(pad, y, w - 2 * pad, e.PreferredHeight + D(36));
                empty.Controls.Add(e);
                f.Controls.Add(empty);
                y = empty.Bottom;
            }
            else
            {
                int rowH = D(66), visible = Math.Min(items.Count, 6);
                bool scroll = items.Count > visible;
                Card card = new Card(sc);
                card.Bounds = new Rectangle(pad, y, w - 2 * pad, visible * rowH + D(10));
                f.Controls.Add(card);
                Pane host = new Pane();
                host.BackColor = p.Surface;
                host.Bounds = new Rectangle(D(5), D(5), card.Width - D(10), card.Height - D(10));
                host.AutoScroll = scroll;
                card.Controls.Add(host);
                int inner = scroll ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
                for (int i = 0; i < items.Count; i++)
                {
                    AppSoundItem it = items[i];
                    AppSoundRow row = new AppSoundRow(sc, it, i > 0);
                    row.Bounds = new Rectangle(0, i * rowH, inner, rowH);
                    IconButton mute = new IconButton(sc, it.Muted ? Glyphs.Muted : Glyphs.Speaker, L.T(it.Muted ? "unmute" : "mute"), false, null);
                    mute.Active = it.Muted;
                    mute.Location = new Point(inner - D(12) - mute.Width, (rowH - mute.Height) / 2);
                    Slider vol = new Slider(sc, 0, 200, 5, it.Volume, D(210));
                    vol.Location = new Point(mute.Left - D(4) - vol.Width, (rowH - vol.Height) / 2);
                    row.TextRight = vol.Left - D(10);
                    mute.Click += delegate
                    {
                        it.Muted = !it.Muted;
                        mute.Glyph = it.Muted ? Glyphs.Muted : Glyphs.Speaker;
                        mute.Active = it.Muted;
                        mute.AccessibleName = L.T(it.Muted ? "unmute" : "mute");
                        row.Invalidate();
                        apply(true);
                    };
                    vol.Changed += delegate
                    {
                        it.Volume = vol.Value;
                        if (it.Muted)
                        {
                            it.Muted = false;
                            mute.Glyph = Glyphs.Speaker;
                            mute.Active = false;
                            row.Invalidate();
                        }
                        apply(false);
                    };
                    vol.Committed += delegate { apply(true); };
                    row.Controls.Add(vol);
                    row.Controls.Add(mute);
                    host.Controls.Add(row);
                }
                y = card.Bottom;
            }
            PillButton ok = new PillButton(sc, L.T("done"), true, delegate { f.DialogResult = DialogResult.OK; f.Close(); });
            ok.Location = new Point(w - pad - ok.Width, y + D(20));
            f.Controls.Add(ok);
            f.ClientSize = new Size(w, ok.Bottom + D(24));
            f.StartPosition = FormStartPosition.CenterParent;
            f.ActiveControl = ok;
            return f;
        }

        public static List<AppSoundItem> Sample()
        {
            List<AppSoundItem> list = new List<AppSoundItem>();
            string[] names = { "Discord", "Google Chrome", "Spotify", "Valorant" };
            int[] vols = { 60, 100, 100, 100 };
            for (int i = 0; i < names.Length; i++)
            {
                AppSoundItem it = new AppSoundItem();
                it.Name = names[i];
                it.Exe = names[i] + ".exe";
                it.Playing = i != 1;
                it.Volume = vols[i];
                it.Muted = names[i] == "Spotify";
                list.Add(it);
            }
            return list;
        }
    }

    internal sealed class AppSoundRow : HoverRow
    {
        private readonly AppSoundItem item;
        private readonly bool divider;
        public int TextRight;

        public AppSoundRow(float sc, AppSoundItem item, bool divider) : base(sc)
        {
            this.item = item;
            this.divider = divider;
            Cursor = Cursors.Default;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            PaintBase(g);
            if (divider && !Hot)
                using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(Sc))))
                    g.DrawLine(pen, D(14), 0, Width - D(14), 0);
            int tx = D(16);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width - D(12)) - tx);
            string sub = item.Muted ? L.T("mutedLabel") : item.Playing ? L.T("playingNow") : null;
            TextFormatFlags fl = TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter;
            if (sub == null)
            {
                TextRenderer.DrawText(g, item.Name, Fonts.Strong(14.5f * Sc), new Rectangle(tx, 0, tw, Height), p.Text, fl);
                return;
            }
            TextRenderer.DrawText(g, item.Name, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(13), tw, D(22)), p.Text, fl);
            TextRenderer.DrawText(g, sub, Fonts.Body(13f * Sc), new Rectangle(tx, D(36), tw, D(20)), p.Muted, fl);
        }
    }
}
