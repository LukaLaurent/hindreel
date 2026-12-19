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
        public bool On = true;
    }

    internal static class AppSounds
    {
        public static string Hint(Settings c)
        {
            if (!AppAudio.Supported) return L.T("appSoundsNeeds");
            if (c.MutedApps.Count == 0) return L.T("appSoundsAll");
            List<string> names = new List<string>();
            foreach (MutedApp m in c.MutedApps) names.Add(m.Name);
            return L.F("appSoundsMuted", string.Join(", ", names.ToArray()));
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
            foreach (MutedApp m in c.MutedApps)
            {
                string k = AppAudio.Key(m.Exe);
                AppSoundItem it;
                if (!map.TryGetValue(k, out it))
                {
                    it = new AppSoundItem();
                    it.Exe = m.Exe;
                    it.Name = m.Name;
                    map[k] = it;
                }
                it.On = false;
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
            {
                f.Text = "Hindreel";
                f.BackColor = p.Bg;
                f.Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
                int w = D(480), pad = D(26);
                Label t = Ui.Text(L.T("appSounds"), Fonts.Head(19f * sc), p.Text, p.Bg);
                t.Location = new Point(pad, D(24));
                t.MaximumSize = new Size(w - 2 * pad, 0);
                f.Controls.Add(t);
                Label b = Ui.Text(L.T("appSoundsText"), Fonts.Body(14f * sc), p.Muted, p.Bg);
                b.Location = new Point(pad, t.Top + t.PreferredHeight + D(10));
                b.MaximumSize = new Size(w - 2 * pad, 0);
                f.Controls.Add(b);
                int y = b.Top + b.PreferredHeight + D(18);
                Action apply = delegate
                {
                    app.Cfg.MutedApps.Clear();
                    foreach (AppSoundItem it in items)
                        if (!it.On)
                        {
                            MutedApp m = new MutedApp();
                            m.Exe = it.Exe;
                            m.Name = it.Name;
                            app.Cfg.MutedApps.Add(m);
                        }
                    app.Cfg.Save();
                    app.Rec.SetMuted(app.Cfg.MutedExes);
                    Log.Info("Apps not recorded: " + (app.Cfg.MutedApps.Count == 0 ? "none" : string.Join(", ", app.Cfg.MutedExes)));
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
                        Toggle tg = new Toggle(sc, it.On);
                        tg.Location = new Point(inner - D(14) - tg.Width, (rowH - tg.Height) / 2);
                        row.TextRight = tg.Left - D(12);
                        tg.Changed += delegate { it.On = tg.Checked; row.Invalidate(); apply(); };
                        row.Click += delegate { tg.Checked = !tg.Checked; it.On = tg.Checked; row.Invalidate(); apply(); };
                        row.Controls.Add(tg);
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
            }
            return f;
        }

        public static List<AppSoundItem> Sample()
        {
            List<AppSoundItem> list = new List<AppSoundItem>();
            string[] names = { "Discord", "Google Chrome", "Spotify", "Valorant" };
            for (int i = 0; i < names.Length; i++)
            {
                AppSoundItem it = new AppSoundItem();
                it.Name = names[i];
                it.Exe = names[i] + ".exe";
                it.Playing = i != 1;
                it.On = names[i] != "Spotify";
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
            TextRenderer.DrawText(g, item.Name, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(13), tw, D(22)), p.Text,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
            string sub = L.T(item.On ? "recorded" : "notRecorded");
            if (item.Playing)
            {
                string play = L.T("playingNow");
                sub += ", " + char.ToLower(play[0]) + play.Substring(1);
            }
            TextRenderer.DrawText(g, sub, Fonts.Body(13f * Sc), new Rectangle(tx, D(36), tw, D(20)), p.Muted,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
        }
    }
}
