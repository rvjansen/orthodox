using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using System.Diagnostics;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Windows.Storage.Pickers;

namespace Nepm;

sealed partial class Editor
{
    static readonly Dictionary<string,string> linked = new(StringComparer.OrdinalIgnoreCase);
    static JsonNode? menus;
    readonly StackPanel extra = new() { Orientation = Orientation.Horizontal, Spacing = 4 };
    static string Home => Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

    string Resolve(string name) => Path.GetFullPath(name.StartsWith("~/") || name.StartsWith("~\\")
        ? Path.Combine(Home, name[2..]) : name, Path.GetDirectoryName(path) ?? Home);

    static bool IsMacro(string name) => name.Length > 0 && name.All(c => char.IsAsciiLetterOrDigit(c) || c == '_')
        && new[] { "xmacros", "macros", "orig/xmacros" }.Any(dir =>
            File.Exists(Path.Combine(Root, dir, name.ToLowerInvariant() + ".x")));

    async Task PickMacro(bool link)
    {
        var picker = new FileOpenPicker();
        WinRT.Interop.InitializeWithWindow.Initialize(picker, Handle);
        foreach (var ext in link ? new[] { ".e" } : new[] { ".x", ".e", ".rexx" }) picker.FileTypeFilter.Add(ext);
        var item = await picker.PickSingleFileAsync();
        if (item != null) await Macro(link ? "link" : "macro", item.Path);
    }

    async Task<int> Choose(JsonNode reply)
    {
        var list = new ListBox { ItemsSource = reply["items"]!.Deserialize<string[]>(),
            SelectedIndex = reply["selected"]!.GetValue<int>(), MaxHeight = 360 };
        var dialog = new ContentDialog { XamlRoot = text.XamlRoot, Title = reply["title"]!.GetValue<string>(),
            Content = list, PrimaryButtonText = "OK", CloseButtonText = "Cancel" };
        return await dialog.ShowAsync() == ContentDialogResult.Primary ? list.SelectedIndex : -1;
    }

    void RenderMenus()
    {
        extra.Children.Clear();
        foreach (var (menu, count) in standardMenus.Values)
            while (menu.Items.Count > count) menu.Items.RemoveAt(count);
        if (menus == null) return;
        string active = menus["active"]!.GetValue<string>();
        foreach (var group in menus["sets"]![active]!.AsArray())
        {
            string title = group!["title"]!.GetValue<string>();
            var flyout = standardMenus.TryGetValue(title, out var existing) ? existing.menu : Menu(extra, title);
            foreach (var item in group["entries"]!.AsArray())
            {
                if (item!["separator"]!.GetValue<bool>()) flyout.Items.Add(new MenuFlyoutSeparator());
                else Item(flyout, item["label"]!.GetValue<string>(),
                    () => Execute(item["command"]!.GetValue<string>()));
            }
        }
    }

    async Task Macro(string kind, string spec)
    {
        string? module = null;
        if (kind == "linked") module = linked[spec.Split(' ', 2)[0]];
        if (kind == "link") spec = Resolve(spec);
        if (kind == "macro")
        {
            var ext = Path.GetExtension(spec).ToLowerInvariant();
            if (ext is ".e" or ".rexx" || (ext == ".x" && (spec.Contains('/') || spec.Contains('\\'))))
            {
                kind = ext[1..];
                spec = Resolve(spec);
            }
            else kind = "x";
        }
        var doc = text.TextDocument;
        string original = Plain();
        int offset = doc.Selection.StartPosition, length = doc.Selection.EndPosition - offset;
        var request = new { kind, spec, visibility, text = original, filename = path ?? "", offset, length, menus, module };
        var info = new ProcessStartInfo(Path.Combine(AppContext.BaseDirectory, "nepm-helper.exe"))
        {
            UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardInput = true, RedirectStandardOutput = true,
            StandardInputEncoding = new UTF8Encoding(false), StandardOutputEncoding = Encoding.UTF8
        };
        info.Environment["NEPMHOME"] = Root;
        using var helper = Process.Start(info)!;
        text.IsReadOnly = true;
        status.Text = "Running " + spec;
        try
        {
            await helper.StandardInput.WriteLineAsync(JsonSerializer.Serialize(request));
            JsonNode reply;
            while (true)
            {
                string line = await helper.StandardOutput.ReadLineAsync() ?? throw new IOException("Macro helper stopped");
                reply = JsonNode.Parse(line)!;
                if (reply["items"] == null) break;
                await helper.StandardInput.WriteLineAsync((await Choose(reply)).ToString());
            }
            await helper.WaitForExitAsync();
            if (helper.ExitCode != 0) throw new IOException("Macro helper failed");
            if (reply["error"] != null) throw new IOException(reply["error"]!.GetValue<string>());
            if (Plain() != original) throw new IOException("Document changed during macro");
            if (reply["names"] != null)
                foreach (var name in reply["names"]!.AsArray())
                    linked[name!.GetValue<string>()] = reply["module"]!.GetValue<string>();
            if (reply["menus"] != null)
            {
                menus = reply["menus"];
                foreach (var window in windows) window.RenderMenus();
            }
            if (reply["text"] != null)
            {
                string value = reply["text"]!.GetValue<string>();
                int caret = reply["offset"]!.GetValue<int>();
                text.IsReadOnly = false;
                if (value != original)
                    doc.GetRange(0, original.Length).SetText(TextSetOptions.None, value);
                if (value != original || reply["menus"] == null) Select(caret, 0);
                ShowFilter(reply["visibility"]?.GetValue<string>() ?? "");
            }
            string message = reply["message"]!.GetValue<string>();
            if (message.Length != 0 || visibility.Length == 0) status.Text = message;
        }
        finally
        {
            text.IsReadOnly = false;
            if (!helper.HasExited) helper.Kill(true);
        }
    }
}
