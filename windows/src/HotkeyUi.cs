// Copyright (c) 2026 Harith Alammash
using System;
using System.Windows.Forms;

namespace Mayki
{
    /// <summary>Receives the shortcut from Windows, whichever app is in front. Needs no special rights and sees no other key.</summary>
    sealed class HotkeyListener : NativeWindow
    {
        readonly Action pressed;
        bool on;
        public HotkeyListener(Action pressed) { this.pressed = pressed; CreateHandle(new CreateParams { Parent = new IntPtr(-3) }); }

        /// <returns>False when another program already has this combination.</returns>
        public bool Set(Hotkey? h)
        {
            if (on) Native.UnregisterHotKey(Handle, 1);
            on = h != null && Native.RegisterHotKey(Handle, 1, h.Value.Mods | 0x4000 /* once per press */, h.Value.Key);
            return on || h == null;
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x312) { pressed(); return; }
            base.WndProc(ref m);
        }
    }

    /// <summary>A box that shows a combination and takes a new one from the keyboard.</summary>
    sealed class HotkeyBox : TextBox
    {
        Hotkey value;
        public event Action<Hotkey> Chosen;
        /// <summary>Raised when the keys pressed can't be a shortcut.</summary>
        public event Action Refused;

        public HotkeyBox(Hotkey h) { value = h; ReadOnly = true; RightToLeft = RightToLeft.No; TextAlign = HorizontalAlignment.Center; BackColor = System.Drawing.Color.White; Text = h.ToString(); ShortcutsEnabled = false; }

        protected override bool ProcessCmdKey(ref Message msg, Keys keys)
        {
            var code = keys & Keys.KeyCode;
            if (code == Keys.Tab && (keys & (Keys.Control | Keys.Alt)) == 0) return base.ProcessCmdKey(ref msg, keys);   // leave the box as usual
            var h = new Hotkey { Key = (int)code, Mods = ((keys & Keys.Alt) != 0 ? Hotkey.Alt : 0) | ((keys & Keys.Control) != 0 ? Hotkey.Ctrl : 0) | ((keys & Keys.Shift) != 0 ? Hotkey.Shift : 0) };
            if (code == Keys.ControlKey || code == Keys.ShiftKey || code == Keys.Menu) { Text = h + "+…"; return true; }
            if (keys == (Keys.Alt | Keys.F4)) return base.ProcessCmdKey(ref msg, keys);
            if (h.Allowed) { value = h; Text = h.ToString(); Chosen?.Invoke(h); } else { Text = value.ToString(); Refused?.Invoke(); }
            return true;
        }
        protected override void OnKeyUp(KeyEventArgs e) { if (e.Modifiers == Keys.None) Text = value.ToString(); base.OnKeyUp(e); }
    }
}
