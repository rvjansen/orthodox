using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using Windows.UI;

namespace Nepm;

sealed partial class Editor
{
    static readonly string Root = Environment.GetEnvironmentVariable("NEPMHOME") ?? AppContext.BaseDirectory;
    static readonly Dictionary<string,string[]> Palettes = JsonSerializer.Deserialize<Dictionary<string,string[]>>(
        File.ReadAllText(Path.Combine(Root, "gui", "palettes.json")))!;
    record Preferences(string Palette = "EPM", string Appearance = "Default", string Font = "Consolas", int Size = 15, bool Menus = true);
    static readonly string PreferencesPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "nepm", "view.json");
    static Preferences preferences = LoadPreferences();
    readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromMilliseconds(120) };
    readonly TextBlock mode = new();
    bool enabled = true;
    IntPtr scanner;
    Color[] colors = Array.Empty<Color>();
    string lastText = "";

    [StructLayout(LayoutKind.Sequential)]
    struct SpanInfo { public nuint start, length; public int bg, fg; }

    const string Library = "nepm_syntax.dll";
    [DllImport(Library)] static extern IntPtr keywords_open(byte[] root, byte[] name);
    [DllImport(Library)] static extern IntPtr keywords_open_lpex(byte[] root, byte[] name);
    [DllImport(Library)] static extern void keywords_close(IntPtr set);
    [DllImport(Library)] static extern int keywords_status(IntPtr set);
    [DllImport(Library)] static extern IntPtr keywords_mode(IntPtr set);
    [DllImport(Library)] static extern IntPtr keywords_scan(IntPtr set, byte[] data, nuint bytes, int utf16, out nuint count);

    static Preferences LoadPreferences()
    {
        try
        {
            var p = JsonSerializer.Deserialize<Preferences>(File.ReadAllText(PreferencesPath));
            if (p?.Palette != null && Palettes.ContainsKey(p.Palette) && p.Size is >= 6 and <= 96 &&
                p.Appearance is "Default" or "Light" or "Dark" && !string.IsNullOrWhiteSpace(p.Font)) return p;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException) { }
        return new();
    }

    void Change(Preferences next)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(PreferencesPath)!);
        File.WriteAllText(PreferencesPath, JsonSerializer.Serialize(next));
        preferences = next;
        foreach (var window in windows) window.Style();
    }

    static Color RGB(string hex)
    {
        int value = Convert.ToInt32(hex, 16);
        return Color.FromArgb(255, (byte)(value >> 16), (byte)(value >> 8), (byte)value);
    }

    void Style()
    {
        menuRow.Visibility = preferences.Menus ? Visibility.Visible : Visibility.Collapsed;
        var panel = (Grid)Content;
        panel.RequestedTheme = Enum.Parse<ElementTheme>(preferences.Appearance);
        text.FontFamily = new FontFamily(preferences.Font);
        text.FontSize = preferences.Size;
        string palette = preferences.Palette;
        colors = Palettes[palette].Select(RGB).ToArray();
        bool dark = panel.ActualTheme == ElementTheme.Dark;
        panel.Background = new SolidColorBrush(RGB(dark ? "202020" : "f3f3f3"));
        if (dark != (palette is "Black" or "Indigo"))
        {
            if (palette == "Solarized")
            {
                colors[0] = RGB("93a1a1");
                colors[15] = RGB("002b36");
            }
            else
            {
                byte Blend(byte c) => (byte)(c / 2 + (dark ? 120 : 0));
                colors = colors.Select(c => Color.FromArgb(255, Blend(c.R), Blend(c.G), Blend(c.B))).ToArray();
                colors[0] = RGB(dark ? "e4e4e4" : "202020");
                colors[15] = RGB(dark ? "1e1e1e" : "f4f1ff");
            }
        }
        ((SolidColorBrush)text.Foreground).Color = colors[0];
        ((SolidColorBrush)text.Background).Color = colors[15];
        UpdateColumns();
        Reload();
    }

    void Release()
    {
        timer.Stop();
        if (scanner != IntPtr.Zero) keywords_close(scanner);
        scanner = IntPtr.Zero;
    }

    void Reload()
    {
        Release();
        var root = Encoding.UTF8.GetBytes(Root + "\0");
        var name = Encoding.UTF8.GetBytes(Path.GetFileName(path) + "\0");
        if (enabled)
        {
            try
            {
                scanner = preferences.Palette is "EPM" or "Solarized"
                    ? keywords_open(root, name) : keywords_open_lpex(root, name);
            }
            catch (DllNotFoundException) { mode.Text = "Build nepm_syntax"; return; }
        }
        Highlight();
    }

    string Plain()
    {
        // RichEdit owns one final paragraph mark even in an empty document.
        // Request it explicitly so user-entered trailing blank lines survive.
        text.TextDocument.GetText(TextGetOptions.AllowFinalEop, out string value);
        return value.EndsWith('\r') ? value[..^1] : value;
    }

    void Select(int start, int length)
    {
        var selection = text.TextDocument.Selection;
        selection.SetRange(start, start + length);
        selection.ScrollIntoView(PointOptions.Start);
    }

    void Highlight()
    {
        timer.Stop();
        var doc = text.TextDocument;
        string source = Plain();
        mode.Text = "Text";
        if (source.Length == 0) return;
        doc.BatchDisplayUpdates();
        try
        {
            var all = doc.GetRange(0, source.Length).CharacterFormat;
            all.ForegroundColor = colors[0];
            all.BackgroundColor = colors[15];
            all.Underline = UnderlineType.None;
            all.Name = preferences.Font;
            all.Size = (float)(preferences.Size * .75);
            if (scanner == IntPtr.Zero) return;
            // Keep RichEdit's UTF-16 offsets while giving the scanner LF line boundaries.
            byte[] data = Encoding.UTF8.GetBytes(source.Replace('\r', '\n'));
            IntPtr spans = keywords_scan(scanner, data, (nuint)data.Length, 1, out var count);
            int state = keywords_status(scanner);
            mode.Text = Marshal.PtrToStringUTF8(keywords_mode(scanner)) + (state switch
                { -1 => " · EPM fallback", 1 => " · DSLSH…", 2 => " · DSLSH", _ => "" });
            if (state == 1) timer.Start();
            for (nuint i = 0; i < count; ++i, spans += Marshal.SizeOf<SpanInfo>())
            {
                var span = Marshal.PtrToStructure<SpanInfo>(spans);
                if (span.start + span.length > (nuint)source.Length) continue;
                var format = doc.GetRange((int)span.start, (int)(span.start + span.length)).CharacterFormat;
                if (span.fg is >= 0 and < 16) format.ForegroundColor = colors[span.fg];
                if (span.bg is >= 0 and < 16) format.BackgroundColor = colors[span.bg];
                if (span.bg == -2) format.Underline = UnderlineType.Single;
            }
        }
        finally { doc.ApplyDisplayUpdates(); }
    }
}
