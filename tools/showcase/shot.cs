using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

// Helpers for tools\showcase: size/move the console window, set its font, capture a window to PNG.
public static class GfShot {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct FontInfo {
        public int cbSize; public int nFont; public short X; public short Y; public int Family; public int Weight;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Face;
    }
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool SetCurrentConsoleFontEx(IntPtr h, bool max, ref FontInfo f);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    public static void SetFont(string face, short size) {
        FontInfo f = new FontInfo(); f.cbSize = Marshal.SizeOf(typeof(FontInfo));
        f.Y = size; f.X = 0; f.Family = 54; f.Weight = 400; f.Face = face;
        SetCurrentConsoleFontEx(GetStdHandle(-11), false, ref f);
    }
    // put this console window at (x, y), always on top, focused
    public static void Place(int x, int y) {
        IntPtr h = GetConsoleWindow();
        SetWindowPos(h, new IntPtr(-1), x, y, 0, 0, 0x0001 | 0x0040);   // HWND_TOPMOST, NOSIZE | SHOWWINDOW
        SetForegroundWindow(h);
    }
    public static bool Capture(string title, string path) {
        SetProcessDPIAware();
        IntPtr h = FindWindow(null, title);
        if (h == IntPtr.Zero) return false;
        RECT r;
        if (DwmGetWindowAttribute(h, 9, out r, Marshal.SizeOf(typeof(RECT))) != 0) GetWindowRect(h, out r);  // 9 = extended frame bounds (no shadow)
        using (Bitmap b = new Bitmap(r.R - r.L, r.B - r.T)) {
            using (Graphics g = Graphics.FromImage(b)) g.CopyFromScreen(r.L, r.T, 0, 0, b.Size);
            b.Save(path, ImageFormat.Png);
        }
        return true;
    }
}
