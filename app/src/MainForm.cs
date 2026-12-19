using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Hindreel
{
    internal sealed class MainForm : Form
    {
        public const int PageHome = 0, PageShortcuts = 1, PageSettings = 2, PageAbout = 3, PageEdit = 4;
        private const int W = 640, H = 700, HeaderH = 64;
        private readonly TrayApp app;
        private float sc;
        private int page;
        public int SettingsSection;
        private Pane header, content;
        private Bitmap logo;
        private Label statusTitle, statusHint, statusMeta, ffLabel;
        private StatusDot dot;
        private ProgressLine ffBar;
        private string signature = "";
        private readonly System.Windows.Forms.Timer tick = new System.Windows.Forms.Timer();
        private int editIndex = -1;
        private Shortcut editing;
        private TextField editSeconds;
        private KeyBox editKeys;
        private Label editError;
        private Segmented editPresets;
        private List<AudioDevice> renderDevices, captureDevices;
        private List<ScreenInfo> screens;
        private readonly HashSet<string> thumbsQueued = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        private static readonly int[] Presets = { 5, 15, 30, 60, 120, 300 };

        public MainForm(TrayApp app, int page)
        {
            this.app = app;
            this.page = page;
            MonitorInfo m = Monitors.AtCursor();
            sc = m == null ? 1f : m.Dpi / 96f;
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            DoubleBuffered = true;
            KeyPreview = true;
            ShowInTaskbar = true;
            Text = "Hindreel";
            Icon = Icons.MakeIcon(Math.Max(32, D(32)), Mark.Ready);
            Size = new Size(D(W), D(H));
            if (m != null) Location = new Point(m.Work.Left + (m.Work.Width - Width) / 2, m.Work.Top + (m.Work.Height - Height) / 2);
            Build();
            tick.Interval = 1000;
            tick.Tick += delegate { Tick(); };
            tick.Start();
            app.ClipsChanged += OnClips;
        }

        private int D(float v) { return (int)Math.Round(v * sc); }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ClassStyle |= 0x20000;
                cp.Style |= 0x20000 | 0x80000;
                return cp;
            }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            Frame.Apply(Handle);
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == Native.WM_DPICHANGED)
            {
                sc = (m.WParam.ToInt32() & 0xFFFF) / 96f;
                RECT r = (RECT)Marshal.PtrToStructure(m.LParam, typeof(RECT));
                Bounds = new Rectangle(r.Left, r.Top, D(W), D(H));
                Build();
                m.Result = IntPtr.Zero;
                return;
            }
            base.WndProc(ref m);
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.Escape && !(ActiveControl is KeyBox))
            {
                if (page == PageEdit) Go(PageShortcuts); else Close();
                return true;
            }
            return base.ProcessCmdKey(ref msg, keyData);
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            tick.Stop();
            tick.Dispose();
            app.ClipsChanged -= OnClips;
            app.SuspendHotkeys(false);
            base.OnFormClosed(e);
        }

        private void OnClips()
        {
            if (page == PageHome) Rebuild();
        }

        public void Rebuild()
        {
            if (IsDisposed) return;
            if (IsHandleCreated) BeginInvoke((Action)Build); else Build();
        }

        private void Go(int p)
        {
            if (p == page) return;
            if (page == PageEdit) app.SuspendHotkeys(false);
            page = p;
            Rebuild();
        }

        public void RefreshState()
        {
            if (IsDisposed) return;
            if (page == PageHome && Signature() != signature) { Build(); return; }
            Tick();
        }

        private void Tick()
        {
            if (page != PageHome || statusTitle == null) return;
            statusTitle.Text = app.StatusTitle();
            statusHint.Text = app.StatusHint();
            if (statusMeta != null) statusMeta.Text = Meta();
            if (dot != null) dot.Mark = app.CurrentMark;
            if (ffBar != null) ffBar.Value = app.DownloadProgress;
            if (ffLabel != null && app.DownloadBusy) ffLabel.Text = L.F("ffBusy", (int)(app.DownloadProgress * 100));
        }

        private string Meta()
        {
            if (app.Recording) return L.F("recMeta", L.Size(app.RecBytes), app.SpaceText());
            if (app.State != RecState.Running) return "";
            if (app.Preview) return L.F("memory", L.Duration(app.Cfg.BufferSeconds), L.Size(Estimate(app.Cfg, null)));
            if (app.Cfg.WindowMode && app.Rec.WindowMissing) return app.Cfg.WindowExe == "" ? L.T("windowNone") : L.F("windowWaiting", app.Cfg.WindowName);
            double secs = Math.Min(app.Rec.BufferedSeconds, app.Cfg.BufferSeconds);
            return L.F("memory", L.Duration(secs), L.Size(app.Rec.MemoryBytes));
        }

        private string Signature()
        {
            StringBuilder sb = new StringBuilder();
            sb.Append(app.State).Append(app.DownloadBusy).Append(app.DownloadError).Append(app.Cfg.Paused).Append(L.Lang).Append(app.Recording).Append(app.RecPaused).Append(app.Saving).Append(app.CountingDown);
            return sb.ToString();
        }

        private void Build()
        {
            if (IsDisposed) return;
            SuspendLayout();
            Control[] old = new Control[Controls.Count];
            Controls.CopyTo(old, 0);
            Controls.Clear();
            foreach (Control c in old) c.Dispose();
            statusTitle = statusHint = statusMeta = ffLabel = null;
            dot = null;
            ffBar = null;

            Palette p = Theme.P;
            BackColor = p.Bg;
            if (logo != null) logo.Dispose();
            logo = Icons.App(D(30), app.CurrentMark == Mark.Off ? Mark.Off : Mark.Ready);

            header = new Pane();
            header.Bounds = new Rectangle(0, 0, ClientSize.Width, D(HeaderH));
            header.BackColor = p.Bg;
            header.Paint += PaintHeader;
            header.MouseDown += Drag;
            Font hf = Fonts.Head(18f * sc);
            int x = D(60) + TextRenderer.MeasureText("Hindreel", hf, Size.Empty, TextFormatFlags.NoPadding).Width + D(14);
            string[] names = { L.T("tabHome"), L.T("tabShortcuts"), L.T("tabSettings"), L.T("tabAbout") };
            for (int i = 0; i < names.Length; i++)
            {
                int index = i;
                TabPill t = new TabPill(sc, names[i], i == page || (i == PageShortcuts && page == PageEdit));
                t.Location = new Point(x, (header.Height - t.Height) / 2);
                t.Click += delegate { Go(index); };
                header.Controls.Add(t);
                x = t.Right + D(2);
            }
            CloseButton close = new CloseButton(sc);
            close.Location = new Point(header.Width - D(15) - close.Width, (header.Height - close.Height) / 2);
            close.Click += delegate { Close(); };
            header.Controls.Add(close);

            content = new Pane();
            content.Bounds = new Rectangle(0, header.Bottom, ClientSize.Width, ClientSize.Height - header.Bottom);
            content.BackColor = p.Bg;
            content.MouseDown += Drag;

            if (page == PageHome) BuildHome();
            else if (page == PageShortcuts) BuildShortcuts();
            else if (page == PageSettings) BuildSettings();
            else if (page == PageAbout) BuildAbout();
            else BuildEdit();

            Controls.Add(content);
            Controls.Add(header);
            ResumeLayout();
            if (IsHandleCreated) Frame.Apply(Handle);
            signature = Signature();
            Tick();
            if (page != PageEdit) ActiveControl = null;
        }

        private void PaintHeader(object sender, PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            Icons.Smooth(g);
            g.DrawImage(logo, D(20), (header.Height - logo.Height) / 2);
            TextRenderer.DrawText(g, "Hindreel", Fonts.Head(18f * sc), new Rectangle(D(60), 0, D(200), header.Height), p.Text,
                TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(sc))))
                g.DrawLine(pen, 0, header.Height - 1, header.Width, header.Height - 1);
        }

        private void Drag(object sender, MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            Native.ReleaseCapture();
            Native.SendMessage(Handle, Native.WM_NCLBUTTONDOWN, new IntPtr(Native.HTCAPTION), IntPtr.Zero);
        }

        private int Pad { get { return D(24); } }
        private int Cw { get { return content.Width - 2 * Pad; } }

        private void Row(Control card, int top, int height, string title, string hint, Control control, Color hintColor)
        {
            Palette p = Theme.P;
            int right = card.Width - D(20);
            if (control != null)
            {
                control.Location = new Point(right - control.Width, top + (height - control.Height) / 2);
                card.Controls.Add(control);
                right = control.Left - D(16);
            }
            Label t = Ui.Text(title, Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            t.MaximumSize = new Size(right - D(20), 0);
            card.Controls.Add(t);
            if (hint == null)
            {
                t.Location = new Point(D(20), top + (height - t.PreferredHeight) / 2);
                return;
            }
            Label h = Ui.Text(hint, Fonts.Body(13f * sc), hintColor.IsEmpty ? p.Muted : hintColor, p.Surface);
            h.MaximumSize = new Size(right - D(20), 0);
            h.AutoEllipsis = true;
            int block = t.PreferredHeight + D(3) + h.PreferredHeight;
            t.Location = new Point(D(20), top + (height - block) / 2);
            h.Location = new Point(D(20), t.Top + t.PreferredHeight + D(3));
            card.Controls.Add(h);
        }

        private Card Rows(int top, int[] heights)
        {
            Card card = new Card(sc);
            int total = 0;
            for (int i = 0; i < heights.Length; i++)
            {
                if (i > 0) card.Dividers.Add(total);
                total += heights[i];
            }
            card.Bounds = new Rectangle(Pad, top, Cw, total);
            content.Controls.Add(card);
            return card;
        }

        private static int Offset(int[] heights, int i)
        {
            int y = 0;
            for (int k = 0; k < i; k++) y += heights[k];
            return y;
        }

        private void BuildHome()
        {
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            RecState st = app.State;

            Card status = new Card(sc);
            status.Bounds = new Rectangle(pad, pad, cw, D(120));
            dot = new StatusDot(sc, 64, app.CurrentMark);
            dot.Location = new Point(D(22), (status.Height - dot.Height) / 2);
            status.Controls.Add(dot);
            List<PillButton> acts = new List<PillButton>();
            bool recording = app.Recording;
            if (recording)
            {
                acts.Add(new PillButton(sc, L.T(app.RecPaused ? "resume" : "pause"), false, delegate { app.ToggleRecordingPause(); }, 36));
                acts.Add(new PillButton(sc, L.T("stop"), true, delegate { app.StopRecording(null); }, 36));
            }
            else if (st == RecState.Running || st == RecState.Paused || st == RecState.Starting || st == RecState.Failed)
            {
                if (st == RecState.Running || st == RecState.Paused || app.CountingDown) acts.Add(new PillButton(sc, L.T(app.CountingDown ? "cancel" : "record"), false, delegate { app.ToggleRecording(); }, 36));
                acts.Add(new PillButton(sc, L.T(app.Cfg.Paused ? "resume" : "pause"), app.Cfg.Paused, delegate { app.TogglePause(); }, 36));
            }
            int ax = cw - D(22);
            for (int i = acts.Count - 1; i >= 0; i--)
            {
                ax -= acts[i].Width;
                acts[i].Left = ax;
                ax -= D(8);
                status.Controls.Add(acts[i]);
            }
            int textRight = (acts.Count > 0 ? acts[0].Left : cw) - D(18);
            int tx = dot.Right + D(18);
            statusTitle = Ui.Text(app.StatusTitle(), Fonts.Head(19f * sc), p.Text, p.Surface);
            statusHint = Ui.Text(app.StatusHint(), Fonts.Body(13.5f * sc), p.Text, p.Surface);
            statusMeta = Ui.Text(Meta(), Fonts.Body(12.5f * sc), p.Muted, p.Surface);
            statusTitle.MaximumSize = statusHint.MaximumSize = statusMeta.MaximumSize = new Size(textRight - tx, 0);
            int tw = textRight - tx;
            foreach (Label l in new[] { statusTitle, statusHint, statusMeta })
            {
                l.AutoSize = false;
                l.Size = new Size(tw, TextRenderer.MeasureText(l.Text.Length > 0 ? l.Text : " ", l.Font, new Size(tw, 0), TextFormatFlags.WordBreak).Height + D(2));
            }
            bool showMeta = statusMeta.Text.Length > 0;
            int block = statusTitle.Height + D(4) + statusHint.Height + (showMeta ? D(4) + statusMeta.Height : 0);
            status.Height = Math.Max(D(120), block + D(40));
            dot.Top = (status.Height - dot.Height) / 2;
            foreach (PillButton a in acts) a.Top = (status.Height - a.Height) / 2;
            statusTitle.Location = new Point(tx - D(1), (status.Height - block) / 2);
            statusHint.Location = new Point(tx, statusTitle.Bottom + D(4));
            statusMeta.Location = new Point(tx, statusHint.Bottom + D(4));
            status.Controls.Add(statusTitle);
            status.Controls.Add(statusHint);
            if (showMeta) status.Controls.Add(statusMeta);
            content.Controls.Add(status);

            int top = status.Bottom + D(16);
            if (st == RecState.NoFfmpeg)
            {
                Card ff = new Card(sc);
                ff.Bounds = new Rectangle(pad, top, cw, D(156));
                Label t = Ui.Text(L.T("ffTitle"), Fonts.Head(16.5f * sc), p.Text, p.Surface);
                t.Location = new Point(D(20), D(18));
                ff.Controls.Add(t);
                ffLabel = Ui.Text(app.DownloadError != null ? L.F("ffError", app.DownloadError) : app.DownloadBusy ? L.F("ffBusy", (int)(app.DownloadProgress * 100)) : L.T("ffText"),
                    Fonts.Body(13.5f * sc), app.DownloadError != null ? p.Danger : p.Muted, p.Surface);
                ffLabel.MaximumSize = new Size(cw - D(40), 0);
                ffLabel.Location = new Point(D(20), t.Bottom + D(6));
                ff.Controls.Add(ffLabel);
                if (app.DownloadBusy)
                {
                    ffBar = new ProgressLine(sc, cw - D(40));
                    ffBar.Location = new Point(D(20), D(112));
                    ffBar.Value = app.DownloadProgress;
                    ff.Controls.Add(ffBar);
                }
                else
                {
                    PillButton dl = new PillButton(sc, L.T("ffDownload"), true, delegate { app.StartDownload(); }, 44);
                    dl.Location = new Point(D(20), ff.Height - D(20) - dl.Height);
                    ff.Controls.Add(dl);
                    PillButton pick = new PillButton(sc, L.T("ffPick"), false, delegate { app.PickFfmpeg(this); }, 44);
                    pick.Location = new Point(dl.Right + D(10), dl.Top);
                    ff.Controls.Add(pick);
                }
                content.Controls.Add(ff);
                top = ff.Bottom + D(16);
            }

            Label head = Ui.Text(L.T("recent"), Fonts.Head(16f * sc), p.Text, p.Bg);
            PillButton open = new PillButton(sc, L.T("openFolder"), false, delegate { app.OpenFolder(); }, 34);
            open.Location = new Point(pad + cw - open.Width, top);
            head.Location = new Point(pad + D(2), top + (open.Height - head.PreferredHeight) / 2);
            content.Controls.Add(head);
            content.Controls.Add(open);

            Card list = new Card(sc);
            list.Bounds = new Rectangle(pad, open.Bottom + D(12), cw, content.Height - open.Bottom - D(12) - pad);
            content.Controls.Add(list);
            List<ClipFile> clips = app.Clips(30);
            if (clips.Count == 0)
            {
                StatusDot g = new StatusDot(sc, 52, Mark.Off);
                g.Location = new Point((list.Width - g.Width) / 2, list.Height / 2 - D(62));
                list.Controls.Add(g);
                Label e1 = Ui.Centered(L.T("noClips"), Fonts.Strong(15f * sc), p.Text, p.Surface, list.Width - D(8), g.Bottom + D(14));
                e1.Left = D(4);
                list.Controls.Add(e1);
                Shortcut s = FirstShortcut();
                if (s != null)
                {
                    Label e2 = Ui.Centered(L.F("noClipsHint", s.Keys.Display()), Fonts.Body(13.5f * sc), p.Muted, p.Surface, list.Width - D(8), e1.Bottom + D(4));
                    e2.Left = D(4);
                    list.Controls.Add(e2);
                }
                return;
            }
            Pane host = new Pane();
            host.BackColor = p.Surface;
            host.Bounds = new Rectangle(D(5), D(5), list.Width - D(10), list.Height - D(10));
            host.AutoScroll = true;
            list.Controls.Add(host);
            int rowH = D(76), y = 0;
            int inner = clips.Count * rowH > host.Height ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
            List<string> missing = new List<string>();
            for (int i = 0; i < clips.Count; i++)
            {
                if (!File.Exists(Thumbs.For(clips[i].Path)) && i < 8) missing.Add(clips[i].Path);
                AddClipRow(host, clips[i], y, inner, rowH, i > 0);
                y += rowH;
            }
            MakeThumbs(missing);
        }

        private Shortcut FirstShortcut()
        {
            Shortcut best = null;
            foreach (Shortcut s in app.Cfg.Shortcuts)
                if (s.On && s.IsClip && !s.Keys.IsEmpty && (best == null || Math.Abs(s.Seconds - 30) < Math.Abs(best.Seconds - 30))) best = s;
            return best;
        }

        private void MakeThumbs(List<string> clips)
        {
            List<string> todo = new List<string>();
            foreach (string c in clips) if (thumbsQueued.Add(c)) todo.Add(c);
            if (todo.Count == 0 || !Ffmpeg.Ready) return;
            ThreadPool.QueueUserWorkItem(delegate
            {
                foreach (string c in todo) Thumbs.Make(c);
                if (!IsDisposed) Rebuild();
            });
        }

        private void AddClipRow(Pane host, ClipFile c, int y, int width, int h, bool divider)
        {
            Palette p = Theme.P;
            ClipRow row = new ClipRow(sc, c, divider);
            row.Bounds = new Rectangle(0, y, width, h);
            row.Click += delegate { Program.OpenPath(c.Path); };
            host.Controls.Add(row);
            int right = width - D(12);
            IconButton del = new IconButton(sc, Glyphs.Trash, L.T("delete"), true, delegate
            {
                if (Dialogs.Confirm(this, L.T("delete"), L.F("confirmDeleteClip", Path.GetFileName(c.Path)), L.T("delete"), true)) app.DeleteClip(c.Path);
            });
            del.Location = new Point(right - del.Width, (h - del.Height) / 2);
            row.Controls.Add(del);
            IconButton folder = new IconButton(sc, Glyphs.Folder, L.T("showInFolder"), false, delegate { Program.ShowInFolder(c.Path); });
            folder.Location = new Point(del.Left - D(4) - folder.Width, del.Top);
            row.Controls.Add(folder);
            IconButton play = new IconButton(sc, Glyphs.Play, L.T("play"), false, delegate { Program.OpenPath(c.Path); });
            play.Location = new Point(folder.Left - D(4) - play.Width, del.Top);
            row.Controls.Add(play);
            row.TextRight = play.Left - D(10);
        }

        private void BuildShortcuts()
        {
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            Label head = Ui.Text(L.T("shortcuts"), Fonts.Head(16f * sc), p.Text, p.Bg);
            PillButton add = new PillButton(sc, "+  " + L.T("add"), true, delegate { Edit(-1); }, 36);
            add.Location = new Point(pad + cw - add.Width, pad);
            head.Location = new Point(pad + D(2), pad + (add.Height - head.PreferredHeight) / 2);
            content.Controls.Add(head);
            content.Controls.Add(add);

            Label foot = Ui.Text(L.F("keepHint", L.Last(app.Cfg.BufferSeconds)), Fonts.Body(13f * sc), p.Muted, p.Bg);
            foot.MaximumSize = new Size(cw - D(4), 0);
            foot.Location = new Point(pad + D(2), content.Height - pad - foot.PreferredHeight);
            content.Controls.Add(foot);

            Card list = new Card(sc);
            list.Bounds = new Rectangle(pad, add.Bottom + D(14), cw, foot.Top - D(14) - add.Bottom - D(14));
            content.Controls.Add(list);
            List<Shortcut> items = app.Cfg.Shortcuts;
            if (items.Count == 0)
            {
                Label e = Ui.Centered(L.T("noShortcuts"), Fonts.Body(14f * sc), p.Muted, p.Surface, list.Width - D(8), 0);
                e.Left = D(4);
                e.Top = (list.Height - e.Height) / 2;
                list.Controls.Add(e);
                return;
            }
            Pane host = new Pane();
            host.BackColor = p.Surface;
            host.Bounds = new Rectangle(D(5), D(5), list.Width - D(10), list.Height - D(10));
            host.AutoScroll = true;
            list.Controls.Add(host);
            int rowH = D(70);
            int inner = items.Count * rowH > host.Height ? host.Width - SystemInformation.VerticalScrollBarWidth : host.Width;
            for (int i = 0; i < items.Count; i++) AddShortcutRow(host, i, i * rowH, inner, rowH);
        }

        private void AddShortcutRow(Pane host, int index, int y, int width, int h)
        {
            Palette p = Theme.P;
            Shortcut s = app.Cfg.Shortcuts[index];
            ShortcutRow row = new ShortcutRow(sc, s, index > 0);
            row.Bounds = new Rectangle(0, y, width, h);
            row.Click += delegate { Edit(index); };
            host.Controls.Add(row);
            int right = width - D(12);
            IconButton del = new IconButton(sc, Glyphs.Trash, L.T("delete"), true, delegate
            {
                app.Cfg.Shortcuts.RemoveAt(index);
                Changed(true);
                Rebuild();
            });
            del.Location = new Point(right - del.Width, (h - del.Height) / 2);
            row.Controls.Add(del);
            IconButton edit = new IconButton(sc, Glyphs.Edit, L.T("editTitle"), false, delegate { Edit(index); });
            edit.Location = new Point(del.Left - D(4) - edit.Width, del.Top);
            row.Controls.Add(edit);
            Toggle on = new Toggle(sc, s.On);
            on.Location = new Point(edit.Left - D(12) - on.Width, (h - on.Height) / 2);
            on.Changed += delegate
            {
                s.On = on.Checked;
                Changed(true);
                row.Invalidate();
            };
            row.Controls.Add(on);
            row.TextRight = on.Left - D(12);
        }

        private void Changed(bool hotkeys)
        {
            app.Cfg.Save();
            if (hotkeys)
            {
                app.ApplyHotkeys();
                app.Rec.KeepSeconds = app.Cfg.BufferSeconds;
            }
        }

        private void Edit(int index)
        {
            editIndex = index;
            editing = index >= 0 ? app.Cfg.Shortcuts[index].Clone() : Shortcut.Make(30, "");
            if (index < 0)
            {
                foreach (int pr in Presets)
                {
                    bool used = false;
                    foreach (Shortcut s in app.Cfg.Shortcuts) if (s.Seconds == pr) used = true;
                    if (!used) { editing.Seconds = pr; break; }
                }
            }
            page = PageEdit;
            Rebuild();
        }

        private void BuildEdit()
        {
            if (editing == null) { editIndex = 0; editing = app.Cfg.Shortcuts.Count > 0 ? app.Cfg.Shortcuts[0].Clone() : Shortcut.Make(30, ""); if (app.Cfg.Shortcuts.Count == 0) editIndex = -1; }
            Palette p = Theme.P;
            int pad = Pad, cw = Cw;
            Label head = Ui.Text(L.T(editIndex < 0 ? "newTitle" : "editTitle"), Fonts.Head(18f * sc), p.Text, p.Bg);
            head.Location = new Point(pad + D(2), pad);
            content.Controls.Add(head);

            Card card = new Card(sc);
            card.Bounds = new Rectangle(pad, head.Bottom + D(16), cw, D(250));
            content.Controls.Add(card);
            Label at = Ui.Text(L.T("action"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            string[] kinds = { "clip", "record", "pause" };
            Segmented kind = new Segmented(sc, new[] { L.T("actClip"), L.T("actRecord"), L.T("actPause") }, Math.Max(0, Array.IndexOf(kinds, editing.Kind)));
            kind.Location = new Point(cw - D(20) - kind.Width, D(16));
            at.Location = new Point(D(20), kind.Top + (kind.Height - at.PreferredHeight) / 2);
            card.Controls.Add(at);
            card.Controls.Add(kind);
            kind.Changed += delegate
            {
                int v;
                if (editSeconds != null && int.TryParse(editSeconds.Value, out v) && v >= 1 && v <= Settings.MaxSeconds) editing.Seconds = v;
                if (editKeys != null) editing.Keys = editKeys.Value;
                editing.Kind = kinds[kind.SelectedIndex];
                Rebuild();
            };
            card.Dividers.Add(kind.Bottom + D(16));
            editSeconds = null;
            editPresets = null;
            int ky = card.Dividers[0] + D(20);
            if (editing.IsClip)
            {
                Label lt = Ui.Text(L.T("length"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
                lt.Location = new Point(D(20), card.Dividers[0] + D(20));
                card.Controls.Add(lt);
                string[] labels = new string[Presets.Length];
                int sel = -1;
                for (int i = 0; i < Presets.Length; i++)
                {
                    labels[i] = L.Duration(Presets[i]);
                    if (Presets[i] == editing.Seconds) sel = i;
                }
                editPresets = new Segmented(sc, labels, sel);
                editPresets.Location = new Point(D(20), lt.Bottom + D(12));
                card.Controls.Add(editPresets);
                editSeconds = new TextField(sc, editing.Seconds.ToString(), D(92));
                editSeconds.Digits = true;
                editSeconds.Location = new Point(cw - D(20) - editSeconds.Width, editPresets.Top - 1);
                card.Controls.Add(editSeconds);
                Label secs = Ui.Text(L.T("seconds"), Fonts.Body(12.5f * sc), p.Muted, p.Surface);
                secs.Location = new Point(editSeconds.Left + D(2), lt.Top + (lt.PreferredHeight - secs.PreferredHeight) / 2);
                card.Controls.Add(secs);
                if (editPresets.Right > editSeconds.Left - D(12)) editSeconds.Top = editPresets.Bottom + D(10);
                editPresets.Changed += delegate
                {
                    editSeconds.Value = Presets[editPresets.SelectedIndex].ToString();
                };
                card.Dividers.Add(Math.Max(editPresets.Bottom, editSeconds.Bottom) + D(20));
                ky = card.Dividers[1] + D(20);
            }
            Label kt = Ui.Text(L.T("keys"), Fonts.Strong(14.5f * sc), p.Text, p.Surface);
            kt.Location = new Point(D(20), ky);
            card.Controls.Add(kt);
            Label kh = Ui.Text(L.T("keysHint"), Fonts.Body(13f * sc), p.Muted, p.Surface);
            kh.Location = new Point(D(20), kt.Bottom + D(3));
            card.Controls.Add(kh);
            editKeys = new KeyBox(sc, editing.Keys);
            editKeys.Size = new Size(D(230), D(44));
            editKeys.Location = new Point(cw - D(20) - editKeys.Width, ky + (kt.PreferredHeight + D(3) + kh.PreferredHeight - editKeys.Height) / 2);
            editKeys.Recording += delegate(bool on) { app.SuspendHotkeys(on); };
            card.Controls.Add(editKeys);
            kh.MaximumSize = new Size(editKeys.Left - D(36), 0);
            card.Height = Math.Max(editKeys.Bottom, kh.Bottom) + D(22);

            editError = Ui.Text("", Fonts.Body(13.5f * sc), p.Danger, p.Bg);
            editError.Location = new Point(pad + D(2), card.Bottom + D(14));
            editError.MaximumSize = new Size(cw, 0);
            content.Controls.Add(editError);

            PillButton save = new PillButton(sc, L.T("save"), true, delegate { SaveEdit(); }, 44);
            save.Location = new Point(pad + cw - save.Width, card.Bottom + D(48));
            content.Controls.Add(save);
            PillButton cancel = new PillButton(sc, L.T("cancel"), false, delegate { Go(PageShortcuts); }, 44);
            cancel.Location = new Point(save.Left - D(10) - cancel.Width, save.Top);
            content.Controls.Add(cancel);
            if (editIndex >= 0)
            {
                PillButton del = new PillButton(sc, L.T("delete"), false, delegate
                {
                    app.Cfg.Shortcuts.RemoveAt(editIndex);
                    Changed(true);
                    Go(PageShortcuts);
                }, 44);
                del.Location = new Point(pad, save.Top);
                content.Controls.Add(del);
            }
            try { ActiveControl = editIndex < 0 ? (Control)editKeys : save; } catch { }
        }

        private void SaveEdit()
        {
            int secs = editing.Seconds;
            if (editing.IsClip && (!int.TryParse(editSeconds.Value, out secs) || secs < 1 || secs > Settings.MaxSeconds))
            {
                editError.Text = L.T("lengthRange");
                return;
            }
            HotkeySpec k = editKeys.Value;
            if (!k.IsEmpty)
                for (int i = 0; i < app.Cfg.Shortcuts.Count; i++)
                    if (i != editIndex && app.Cfg.Shortcuts[i].Keys.Serialize() == k.Serialize())
                    {
                        editError.Text = L.T("duplicateKey");
                        return;
                    }
            editing.Seconds = secs;
            editing.Keys = k;
            if (editIndex >= 0) app.Cfg.Shortcuts[editIndex] = editing;
            else app.Cfg.Shortcuts.Add(editing);
            app.Cfg.Shortcuts.Sort(delegate(Shortcut a, Shortcut b) { return a.Order.CompareTo(b.Order); });
            Changed(true);
            Go(PageShortcuts);
        }

        private void BuildSettings()
        {
            Palette p = Theme.P;
            int pad = Pad;
            string[] secs = { L.T("secGeneral"), L.T("secVideo"), L.T("secAudio"), L.T("secClips") };
            Segmented tabs = new Segmented(sc, secs, SettingsSection);
            tabs.Location = new Point(pad, pad);
            tabs.Changed += delegate { SettingsSection = tabs.SelectedIndex; Rebuild(); };
            content.Controls.Add(tabs);
            int top = tabs.Bottom + D(16);
            if (SettingsSection == 1) BuildVideo(top);
            else if (SettingsSection == 2) BuildAudio(top);
            else if (SettingsSection == 3) BuildClips(top);
            else BuildGeneral(top);
        }

        private Segmented Seg(string[] items, int selected, Action<int> changed)
        {
            Segmented s = new Segmented(sc, items, Math.Max(0, selected));
            s.Changed += delegate { changed(s.SelectedIndex); };
            return s;
        }

        private Toggle Tog(bool value, Action<bool> changed)
        {
            Toggle t = new Toggle(sc, value);
            t.Changed += delegate { changed(t.Checked); };
            return t;
        }

        private void CaptureCard() { app.Cfg.Save(); app.RestartSoon(); }

        private void BuildVideo(int top)
        {
            Settings c = app.Cfg;
            if (screens == null) screens = Screens.List();
            int[] hs = { D(64), D(70), D(64), D(64), D(64), D(70), D(64) };
            Card card = Rows(top, hs);
            string[] scr = new string[Math.Max(1, screens.Count)];
            int si = 0;
            ScreenInfo cur = Screens.Find(screens, c.Screen);
            for (int i = 0; i < screens.Count; i++)
            {
                scr[i] = Screens.Label(screens[i], i);
                if (screens[i] == cur) si = i;
            }
            if (screens.Count == 0) scr[0] = L.T("errNoScreen");
            Choice screen = new Choice(sc, scr, si, D(250));
            screen.Changed += delegate
            {
                if (screens.Count == 0) return;
                c.Screen = screens[screen.SelectedIndex].Device;
                CaptureCard();
                Rebuild();
            };
            string[] modes = { "screen", "window" };
            Row(card, 0, hs[0], L.T("capture"), null, Seg(new[] { L.T("captureScreen"), L.T("captureWindow") }, c.WindowMode ? 1 : 0, delegate(int i)
            {
                c.CaptureMode = modes[i];
                if (c.WindowMode && string.IsNullOrEmpty(c.WindowExe))
                {
                    WinInfo big = null;
                    foreach (WinInfo wi in AppWindows.List())
                        if (!wi.Minimized && (big == null || (long)wi.Width * wi.Height > (long)big.Width * big.Height)) big = wi;
                    if (big != null) { c.WindowExe = big.Exe; c.WindowName = big.Name; }
                }
                CaptureCard();
                Rebuild();
            }), Color.Empty);
            if (!c.WindowMode) Row(card, Offset(hs, 1), hs[1], L.T("screen"), null, screen, Color.Empty);
            else
            {
                screen.Dispose();
                List<WinInfo> wins = AppWindows.List();
                List<string> labels = new List<string>();
                List<WinInfo> map = new List<WinInfo>();
                bool open = false;
                foreach (WinInfo wi in wins) if (AppAudio.Key(wi.Exe) == AppAudio.Key(c.WindowExe)) open = true;
                if (!open && c.WindowExe != "") { labels.Add(L.F("windowClosed", c.WindowName)); map.Add(null); }
                int ws = 0;
                foreach (WinInfo wi in wins)
                {
                    if (AppAudio.Key(wi.Exe) == AppAudio.Key(c.WindowExe)) ws = labels.Count;
                    labels.Add(wi.Name);
                    map.Add(wi);
                }
                if (labels.Count == 0) { labels.Add(L.T("noWindows")); map.Add(null); }
                Choice wc = new Choice(sc, labels.ToArray(), ws, D(250));
                wc.Changed += delegate
                {
                    WinInfo wi = map[wc.SelectedIndex];
                    if (wi == null) return;
                    c.WindowExe = wi.Exe;
                    c.WindowName = wi.Name;
                    CaptureCard();
                    Rebuild();
                };
                Row(card, Offset(hs, 1), hs[1], L.T("window"), c.WindowExe == "" ? L.T("windowNone") : !open ? L.T("windowClosedHint") : null, wc, Color.Empty);
            }
            Row(card, Offset(hs, 2), hs[2], L.T("fps"), null, Seg(new[] { "30", "60" }, c.Fps == 30 ? 0 : 1, delegate(int i) { c.Fps = i == 0 ? 30 : 60; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] q = { "low", "medium", "high", "max" };
            Row(card, Offset(hs, 3), hs[3], L.T("quality"), null, Seg(new[] { L.T("qLow"), L.T("qMedium"), L.T("qHigh"), L.T("qMax") }, Array.IndexOf(q, c.Quality), delegate(int i) { c.Quality = q[i]; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] r = { "native", "1080", "720" };
            Row(card, Offset(hs, 4), hs[4], L.T("resolution"), null, Seg(new[] { L.T("resNative"), "1080p", "720p" }, Array.IndexOf(r, c.Resolution), delegate(int i) { c.Resolution = r[i]; CaptureCard(); Rebuild(); }), Color.Empty);
            string[] e = { "auto", "gpu", "cpu" };
            string now = app.State == RecState.Running ? L.F("encHint", app.Rec.EncoderName == "cpu" ? L.T("encoderCpu") : L.T("encoderGpu")) : null;
            Row(card, Offset(hs, 5), hs[5], L.T("encoder"), now, Seg(new[] { L.T("encAuto"), L.T("encoderGpu"), L.T("encoderCpu") }, Array.IndexOf(e, c.Encoder), delegate(int i) { c.Encoder = e[i]; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 6), hs[6], L.T("cursor"), null, Tog(c.Cursor, delegate(bool v) { c.Cursor = v; CaptureCard(); }), Color.Empty);

            long bytes = Estimate(c, cur);
            Label foot = Ui.Text(L.F("memoryUse", L.Size(bytes), L.Duration(c.BufferSeconds)) + (c.Resolution != "native" ? "  " + L.T("resHint") : ""), Fonts.Body(13f * sc), Theme.P.Muted, Theme.P.Bg);
            foot.MaximumSize = new Size(Cw - D(4), 0);
            foot.Location = new Point(Pad + D(2), card.Bottom + D(14));
            content.Controls.Add(foot);
        }

        private static long Estimate(Settings c, ScreenInfo s)
        {
            int w = s == null ? 1920 : s.Width, h = s == null ? 1080 : s.Height;
            int target = c.Resolution == "1080" ? 1080 : c.Resolution == "720" ? 720 : 0;
            if (target > 0 && h > target) { w = w * target / h; h = target; }
            double baseRate = c.Quality == "low" ? 6 : c.Quality == "high" ? 20 : c.Quality == "max" ? 35 : 12;
            double factor = Math.Pow((double)w * h * c.Fps / (1920.0 * 1080 * 60), 0.75);
            double kbps = Math.Max(1500, baseRate * 1000 * Math.Max(0.3, factor)) + (c.SystemAudio || c.Mic ? 320 : 0);
            return (long)(kbps * 1000 / 8 * (c.BufferSeconds + 3));
        }

        private void BuildAudio(int top)
        {
            Settings c = app.Cfg;
            if (renderDevices == null) renderDevices = AudioDevices.List(AudioDevices.Render);
            if (captureDevices == null) captureDevices = AudioDevices.List(AudioDevices.Capture);
            int[] hs = { D(66), D(60), D(60), D(70), D(66), D(60), D(60), D(72) };
            Card card = Rows(top, hs);
            Row(card, 0, hs[0], L.T("systemAudio"), L.T("systemAudioHint"), Tog(c.SystemAudio, delegate(bool v) { c.SystemAudio = v; CaptureCard(); Rebuild(); }), Color.Empty);
            Row(card, Offset(hs, 1), hs[1], L.T("device"), null, DeviceChoice(renderDevices, c.SystemDevice, c.SystemAudio, delegate(string id) { c.SystemDevice = id; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("systemVolume"), null, Volume(c.SystemGain, 200, c.SystemAudio, delegate(int v) { c.SystemGain = v; }), Color.Empty);
            PillButton apps = new PillButton(sc, L.T("adjust"), false, delegate { AppSounds.Show(this, sc, app); Rebuild(); }, 34);
            apps.Enabled = c.SystemAudio && AppAudio.Supported;
            Row(card, Offset(hs, 3), hs[3], L.T("appSounds"), AppSounds.Hint(c), apps, Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("mic"), L.T("micHint"), Tog(c.Mic, delegate(bool v) { c.Mic = v; CaptureCard(); Rebuild(); }), Color.Empty);
            Row(card, Offset(hs, 5), hs[5], L.T("device"), null, DeviceChoice(captureDevices, c.MicDevice, c.Mic, delegate(string id) { c.MicDevice = id; CaptureCard(); }), Color.Empty);
            Row(card, Offset(hs, 6), hs[6], L.T("micVolume"), null, Volume(c.MicGain, 300, c.Mic, delegate(int v) { c.MicGain = v; }), Color.Empty);
            Toggle sep = Tog(c.SeparateTracks, delegate(bool v) { c.SeparateTracks = v; CaptureCard(); });
            sep.Enabled = c.Mic && c.SystemAudio;
            Row(card, Offset(hs, 7), hs[7], L.T("separate"), L.T("separateHint"), sep, Color.Empty);
        }

        private Slider Volume(int value, int max, bool enabled, Action<int> set)
        {
            Slider s = new Slider(sc, 0, max, 5, value, D(270));
            s.Enabled = enabled;
            s.Changed += delegate { set(s.Value); app.Rec.SetGains(app.Cfg.SystemGain, app.Cfg.MicGain); };
            s.Committed += delegate { app.Cfg.Save(); };
            return s;
        }

        private Choice DeviceChoice(List<AudioDevice> list, string current, bool enabled, Action<string> changed)
        {
            string[] names = new string[list.Count + 1];
            names[0] = L.T("defaultDevice");
            int sel = 0;
            for (int i = 0; i < list.Count; i++)
            {
                names[i + 1] = list[i].Name;
                if (list[i].Id == current) sel = i + 1;
            }
            Choice ch = new Choice(sc, names, sel, D(270));
            ch.Enabled = enabled;
            ch.Changed += delegate { changed(ch.SelectedIndex == 0 ? "" : list[ch.SelectedIndex - 1].Id); };
            return ch;
        }

        private void BuildClips(int top)
        {
            Settings c = app.Cfg;
            int[] hs = { D(76), D(76), D(76), D(64), D(64), D(76) };
            Card card = Rows(top, hs);
            Pane folderBox = new Pane();
            folderBox.BackColor = Theme.P.Surface;
            PillButton changeF = new PillButton(sc, L.T("change"), false, delegate { PickClipFolder(); }, 34);
            IconButton openF = new IconButton(sc, Glyphs.Folder, L.T("openFolder"), false, delegate { app.OpenFolder(); });
            folderBox.Size = new Size(changeF.Width + D(6) + openF.Width, Math.Max(changeF.Height, openF.Height));
            openF.Location = new Point(0, (folderBox.Height - openF.Height) / 2);
            changeF.Location = new Point(openF.Right + D(6), (folderBox.Height - changeF.Height) / 2);
            folderBox.Controls.Add(openF);
            folderBox.Controls.Add(changeF);
            Row(card, 0, hs[0], L.T("folder"), c.ClipFolder, folderBox, Color.Empty);
            Row(card, Offset(hs, 1), hs[1], L.T("format"), L.T("formatHint"), Seg(new[] { "MP4", "MKV" }, c.Format == "mkv" ? 1 : 0, delegate(int i) { c.Format = i == 1 ? "mkv" : "mp4"; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("nameAfterApp"), L.T("nameAfterAppHint"), Tog(c.NameAfterApp, delegate(bool v) { c.NameAfterApp = v; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 3), hs[3], L.T("sound"), null, Tog(c.Sound, delegate(bool v) { c.Sound = v; c.Save(); if (v) Chime.Play(true); }), Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("message"), null, Tog(c.Message, delegate(bool v) { c.Message = v; c.Save(); }), Color.Empty);
            Row(card, Offset(hs, 5), hs[5], L.T("countdown"), L.T("countdownHint"), Tog(c.Countdown, delegate(bool v) { c.Countdown = v; c.Save(); }), Color.Empty);
            string free = app.SpaceText();
            if (free.Length == 0) return;
            Label foot = Ui.Text(L.Cap(free), Fonts.Body(13f * sc), Theme.P.Muted, Theme.P.Bg);
            foot.MaximumSize = new Size(Cw - D(4), 0);
            foot.Location = new Point(Pad + D(2), card.Bottom + D(14));
            content.Controls.Add(foot);
        }

        private void PickClipFolder()
        {
            using (FolderBrowserDialog d = new FolderBrowserDialog())
            {
                d.Description = L.T("pickFolder");
                d.SelectedPath = app.Cfg.ClipFolder;
                d.ShowNewFolderButton = true;
                if (d.ShowDialog(this) != DialogResult.OK) return;
                app.Cfg.Folder = string.Equals(d.SelectedPath, Settings.DefaultFolder, StringComparison.OrdinalIgnoreCase) ? "" : d.SelectedPath;
                app.Cfg.Save();
                Log.Info("Clips folder: " + app.Cfg.ClipFolder);
                Rebuild();
            }
        }

        private void BuildGeneral(int top)
        {
            Settings c = app.Cfg;
            Palette p = Theme.P;
            int[] hs = Program.IsExe && !Program.Packaged ? new[] { D(64), D(64), D(76), D(76), D(64) } : new[] { D(64), D(64), D(76), D(76), D(64), D(76) };
            Card card = Rows(top, hs);
            Row(card, 0, hs[0], L.T("language"), null, Seg(new[] { "English", "Français" }, c.Language == "fr" ? 1 : 0, delegate(int i) { app.SetLanguage(i == 1 ? "fr" : "en"); }), Color.Empty);
            string[] th = { "light", "system", "dark" };
            Row(card, Offset(hs, 1), hs[1], L.T("theme"), null, Seg(new[] { L.T("themeLight"), L.T("themeSystem"), L.T("themeDark") }, Array.IndexOf(th, c.Theme), delegate(int i) { app.SetTheme(th[i]); }), Color.Empty);
            Row(card, Offset(hs, 2), hs[2], L.T("startup"), L.T("startupHint"), Tog(c.StartWithWindows, delegate(bool v) { c.StartWithWindows = v; c.Save(); Startup.Set(v); }), Color.Empty);
            string ver = Ffmpeg.Ready ? "FFmpeg " + Ffmpeg.Version : L.T("ffMissing");
            Row(card, Offset(hs, 3), hs[3], L.T("ffmpeg"), ver, new PillButton(sc, L.T("change"), false, delegate { app.PickFfmpeg(this); }, 34), Color.Empty);
            Row(card, Offset(hs, 4), hs[4], L.T("logs"), null, new PillButton(sc, L.T("open"), false, delegate { Directory.CreateDirectory(Program.LogsDir); Program.OpenPath(Program.LogsDir); }, 34), Color.Empty);
            if (Program.Packaged) Row(card, Offset(hs, 5), hs[5], L.T("wDesktop"), null, Tog(Install.StoreShortcut, delegate(bool v) { Install.SetStoreShortcut(v); }), Color.Empty);
            else if (Program.IsExe) { }
            else if (Install.IsInstalledCopy)
            {
                PillButton un = new PillButton(sc, L.T("uninstall"), false, delegate { Uninstall(); }, 34);
                Row(card, Offset(hs, 5), hs[5], L.T("uninstallTitle"), L.T("uninstallHint"), un, Color.Empty);
            }
            else
            {
                PillButton inst = new PillButton(sc, L.T("install"), true, delegate { InstallNow(); }, 34);
                Row(card, Offset(hs, 5), hs[5], L.T("installTitle"), L.T("installHint"), inst, Color.Empty);
            }
        }

        private void Uninstall()
        {
            if (!Dialogs.Confirm(this, L.T("uninstallTitle"), L.F("uninstallAsk", app.Cfg.ClipFolder), L.T("uninstall"), true)) return;
            Install.Uninstall();
            Dialogs.Info(this, L.T("uninstallTitle"), L.F("uninstallDone", app.Cfg.ClipFolder));
            app.ExitApp();
        }

        private void InstallNow()
        {
            string installed;
            DialogResult r;
            using (WelcomeForm w = new WelcomeForm(app.Cfg))
            {
                w.StartPosition = FormStartPosition.CenterParent;
                r = w.ShowDialog(this);
                installed = w.InstalledScript;
            }
            if (r != DialogResult.OK) return;
            if (installed != null)
            {
                Install.Launch(installed);
                app.ExitApp();
            }
            else Rebuild();
        }

        private void BuildAbout()
        {
            Palette p = Theme.P;
            int w = content.Width;
            ImageBox big = new ImageBox(sc, Icons.App(D(96), Mark.Ready));
            big.Location = new Point((w - big.Width) / 2, D(48));
            content.Controls.Add(big);
            Label name = Ui.Centered("Hindreel", Fonts.Head(28f * sc), p.Text, p.Bg, w, big.Bottom + D(18));
            content.Controls.Add(name);
            Label ver = Ui.Centered(L.F("versionLabel", Program.Version), Fonts.Body(14f * sc), p.Muted, p.Bg, w, name.Bottom + D(2));
            content.Controls.Add(ver);
            Label about = Ui.Centered(L.T("about"), Fonts.Body(15f * sc), p.Text, p.Bg, w - D(120), ver.Bottom + D(22));
            about.Left = D(60);
            content.Controls.Add(about);
            Label ff = Ui.Centered(L.T("ffCredit"), Fonts.Body(13f * sc), p.Muted, p.Bg, w - D(120), about.Bottom + D(26));
            ff.Left = D(60);
            content.Controls.Add(ff);
            NovaLink nova = new NovaLink(sc, "NovaFox", L.T("novaSub"));
            nova.Location = new Point((w - nova.Width) / 2, content.Height - D(28) - nova.Height);
            content.Controls.Add(nova);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && logo != null) logo.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class StatusDot : Painted
    {
        private Mark mark;

        public StatusDot(float sc, int size, Mark mark) : base(sc)
        {
            this.mark = mark;
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Cursor = Cursors.Default;
            Size = new Size(D(size), D(size));
        }

        public Mark Mark
        {
            get { return mark; }
            set { if (mark != value) { mark = value; Invalidate(); } }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = Prepare(e);
            Palette p = Theme.P;
            Color circle = mark == Mark.Ready || mark == Mark.Saving ? Theme.Charcoal : mark == Mark.Problem ? p.OrangeSoft : p.HoverFill;
            using (SolidBrush br = new SolidBrush(circle)) g.FillEllipse(br, 0, 0, Width - 1, Height - 1);
            float s = Width * 0.86f;
            if (mark == Mark.Off && Width > D(30) && Program.App != null && Program.App.Cfg.Paused)
            {
                Icons.Draw(g, Glyphs.Pause, new RectangleF((Width - s * 0.5f) / 2f, (Height - s * 0.5f) / 2f, s * 0.5f, s * 0.5f), p.Faint, 2f * Sc);
                return;
            }
            Icons.DrawReel(g, new RectangleF((Width - s) / 2f, (Height - s) / 2f, s, s), mark);
        }
    }

    internal sealed class ClipRow : HoverRow
    {
        private readonly ClipFile clip;
        private readonly bool divider;
        private Image thumb;
        public int TextRight;

        public ClipRow(float sc, ClipFile clip, bool divider) : base(sc)
        {
            this.clip = clip;
            this.divider = divider;
            try
            {
                string t = Thumbs.For(clip.Path);
                if (File.Exists(t)) thumb = Image.FromStream(new MemoryStream(File.ReadAllBytes(t)));
            }
            catch { thumb = null; }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Palette p = Theme.P;
            PaintBase(g);
            if (divider && !Hot)
                using (Pen pen = new Pen(p.Border, Math.Max(1f, (float)Math.Floor(Sc))))
                    g.DrawLine(pen, D(14), 0, Width - D(14), 0);
            RectangleF box = new RectangleF(D(14), (Height - D(54)) / 2f, D(96), D(54));
            using (GraphicsPath path = Icons.Rounded(box, 8 * Sc))
            {
                using (SolidBrush br = new SolidBrush(Theme.Charcoal)) g.FillPath(br, path);
                if (thumb != null)
                {
                    Region old = g.Clip;
                    g.SetClip(path);
                    float r = Math.Max(box.Width / thumb.Width, box.Height / thumb.Height);
                    float w = thumb.Width * r, h = thumb.Height * r;
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.DrawImage(thumb, box.X + (box.Width - w) / 2f, box.Y + (box.Height - h) / 2f, w, h);
                    g.Clip = old;
                }
                else Icons.Draw(g, Glyphs.Film, RectangleF.Inflate(box, -D(28), -D(10)), Theme.Grey, 1.6f * Sc);
            }
            int tx = (int)box.Right + D(14);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width - D(12)) - tx);
            string name = Path.GetFileNameWithoutExtension(clip.Path);
            TextRenderer.DrawText(g, name, Fonts.Strong(14f * Sc), new Rectangle(tx, D(17), tw, D(22)), p.Text,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
            string when = clip.Time.Date == DateTime.Today ? clip.Time.ToString("HH:mm") : (L.Lang == "fr" ? clip.Time.ToString("dd/MM HH:mm") : clip.Time.ToString("MMM d, HH:mm", System.Globalization.CultureInfo.GetCultureInfo("en-US")));
            TextRenderer.DrawText(g, L.Size(clip.Bytes) + ", " + when + ", " + Path.GetExtension(clip.Path).TrimStart('.').ToUpperInvariant(), Fonts.Body(13f * Sc),
                new Rectangle(tx, D(40), tw, D(20)), p.Muted, TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && thumb != null) thumb.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class ShortcutRow : HoverRow
    {
        private readonly Shortcut s;
        private readonly bool divider;
        public int TextRight;

        public ShortcutRow(float sc, Shortcut s, bool divider) : base(sc)
        {
            this.s = s;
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
            Font bf = Fonts.Head(15f * Sc);
            RectangleF b = new RectangleF(D(14), (Height - D(40)) / 2f, D(76), D(40));
            using (GraphicsPath path = Icons.Rounded(b, 10 * Sc))
            using (SolidBrush br = new SolidBrush(s.On ? p.OrangeSoft : p.HoverFill))
                g.FillPath(br, path);
            Color bc = s.On ? p.Text : p.Faint;
            if (s.IsClip)
                TextRenderer.DrawText(g, L.Duration(s.Seconds), bf, Rectangle.Round(b), bc,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            else if (s.Kind == "record")
            {
                Font rf = Fonts.Head(13f * Sc);
                Size ts = TextRenderer.MeasureText(g, L.T("badgeRec"), rf, Size.Empty, TextFormatFlags.NoPadding);
                float dd = D(10), gap = D(6), total = dd + gap + ts.Width;
                float x0 = b.X + (b.Width - total) / 2f;
                using (SolidBrush rb = new SolidBrush(s.On ? Color.FromArgb(0xE5, 0x48, 0x48) : p.Faint))
                    g.FillEllipse(rb, x0, b.Y + (b.Height - dd) / 2f, dd, dd);
                TextRenderer.DrawText(g, L.T("badgeRec"), rf, new Point((int)(x0 + dd + gap), (int)(b.Y + (b.Height - ts.Height) / 2f)), bc, TextFormatFlags.NoPadding);
            }
            else
                using (SolidBrush pb = new SolidBrush(bc))
                {
                    float bw = D(5), bh = D(16), cx = b.X + b.Width / 2f, cy = b.Y + b.Height / 2f;
                    using (GraphicsPath l = Icons.Rounded(new RectangleF(cx - bw - D(2.5f), cy - bh / 2f, bw, bh), 2 * Sc)) g.FillPath(pb, l);
                    using (GraphicsPath r = Icons.Rounded(new RectangleF(cx + D(2.5f), cy - bh / 2f, bw, bh), 2 * Sc)) g.FillPath(pb, r);
                }
            int tx = (int)b.Right + D(16);
            int tw = Math.Max(D(40), (TextRight > 0 ? TextRight : Width) - tx);
            string title = s.IsClip ? L.Cap(L.F("saveLastN", L.Last(s.Seconds))) : L.T(s.Kind == "record" ? "kindRecord" : "kindPause");
            TextRenderer.DrawText(g, title, Fonts.Strong(14.5f * Sc), new Rectangle(tx, D(14), tw, D(22)), s.On ? p.Text : p.Muted,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
            string keys = s.Keys.IsEmpty ? L.T("noKey") : s.Keys.Display();
            Color kc = p.Muted;
            if (s.Taken && s.On) { keys += "  " + L.T("keyTaken"); kc = p.Danger; }
            TextRenderer.DrawText(g, keys, Fonts.Body(13f * Sc), new Rectangle(tx, D(37), tw, D(20)), kc,
                TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.VerticalCenter);
        }
    }
}
