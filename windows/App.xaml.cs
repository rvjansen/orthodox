using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using System.Diagnostics;
using System.Text;
using Windows.Storage.Pickers;
using Windows.System;

namespace Nepm;

public partial class App : Application
{
    public App() => InitializeComponent();
    protected override void OnLaunched(LaunchActivatedEventArgs args) => new Editor().Activate();
}

sealed class Editor : Window
{
    static readonly List<Editor> windows = new();
    readonly TextBox text = new()
    {
        AcceptsReturn = true, TextWrapping = TextWrapping.NoWrap,
        FontFamily = new FontFamily("Consolas"), FontSize = 15,
        IsSpellCheckEnabled = false, IsTextPredictionEnabled = false,
        VerticalContentAlignment = VerticalAlignment.Top
    };
    readonly TextBox command = new() { PlaceholderText = "Command   ·   f text   ·   g line   ·   upper" };
    readonly TextBlock status = new() { TextTrimming = TextTrimming.CharacterEllipsis };
    string? path;
    string newline = "\r\n";
    bool bom, dirty, busy, closing;
    IntPtr Handle => WinRT.Interop.WindowNative.GetWindowHandle(this);

    static void OpenDocument(string file)
    {
        byte[] data = File.ReadAllBytes(file);
        bool hasBom = data.AsSpan().StartsWith(Encoding.UTF8.Preamble);
        string source = new UTF8Encoding(false, true).GetString(data.AsSpan(hasBom ? 3 : 0));
        if (source.Contains('\0')) throw new InvalidDataException("Binary file");
        new Editor(file, source, hasBom).Activate();
    }

    public Editor(string? file = null, string source = "", bool hasBom = false)
    {
        path = file;
        bom = hasBom;
        if (file != null)
        {
            newline = source.Contains("\r\n") ? "\r\n" : source.Contains('\r') ? "\r" : "\n";
            text.Text = source.Replace("\r\n", "\r").Replace('\n', '\r');
        }
        windows.Add(this);
        Closed += (_, _) => windows.Remove(this);
        var grid = new Grid { Padding = new Thickness(6), RowSpacing = 5 };
        var bar = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 5 };
        void Add(string label, Func<Task> action)
        {
            var button = new Button { Content = label };
            button.Click += async (_, _) => await Run(action);
            bar.Children.Add(button);
        }
        Add("New", () => Dispatch("new"));
        Add("Open", () => Dispatch("open"));
        Add("Save", () => Save(path));
        Add("Save As", () => Save(null));
        Add("Command", () => { command.Focus(FocusState.Programmatic); return Task.CompletedTask; });
        foreach (FrameworkElement child in new FrameworkElement[] { bar, text, command, status })
        {
            Grid.SetRow(child, grid.RowDefinitions.Count);
            grid.RowDefinitions.Add(new RowDefinition { Height = child == text ? new GridLength(1, GridUnitType.Star) : GridLength.Auto });
            grid.Children.Add(child);
        }
        Content = grid;
        UpdateTitle();
        text.BeforeTextChanging += (_, args) =>
        {
            if (args.NewText != text.Text) { dirty = true; UpdateTitle(); }
        };
        command.KeyDown += async (_, args) =>
        {
            if (args.Key != VirtualKey.Enter) return;
            args.Handled = true;
            await Run(Execute);
        };
        AppWindow.Closing += (_, args) =>
        {
            if (closing) return;
            args.Cancel = busy || dirty;
            if (dirty && !busy) DispatcherQueue.TryEnqueue(async () => await Run(ConfirmClose));
        };
    }

    void UpdateTitle() => Title = (dirty ? "* " : "") + (path ?? "Untitled") + " — nepm";

    async Task Run(Func<Task> action)
    {
        if (busy) return;
        busy = true;
        try { await action(); }
        catch (Exception ex) { status.Text = ex.Message; }
        finally { busy = false; }
    }

    async Task ConfirmClose()
    {
        var dialog = new ContentDialog
        {
            XamlRoot = text.XamlRoot, Title = "Save changes before closing?",
            PrimaryButtonText = "Save", SecondaryButtonText = "Discard", CloseButtonText = "Cancel"
        };
        var choice = await dialog.ShowAsync();
        if (choice == ContentDialogResult.None ||
            (choice == ContentDialogResult.Primary && !await Save(path))) return;
        closing = true;
        Close();
    }

    async Task<bool> Save(string? target)
    {
        if (target == null)
        {
            var picker = new FileSavePicker { SuggestedFileName = Path.GetFileName(path) ?? "Untitled" };
            WinRT.Interop.InitializeWithWindow.Initialize(picker, Handle);
            var ext = Path.GetExtension(path);
            picker.FileTypeChoices.Add("Text", new[] { string.IsNullOrEmpty(ext) ? ".txt" : ext });
            target = (await picker.PickSaveFileAsync())?.Path;
            if (target == null) return false;
        }
        string temp = Path.Combine(Path.GetDirectoryName(target)!, Path.GetRandomFileName());
        try
        {
            File.WriteAllText(temp, text.Text.Replace("\r\n", "\r").Replace('\n', '\r').Replace("\r", newline), new UTF8Encoding(bom, true));
            if (File.Exists(target)) File.Replace(temp, target, null);
            else File.Move(temp, target);
        }
        finally { File.Delete(temp); }
        path = target;
        dirty = false;
        UpdateTitle();
        status.Text = "Saved " + target;
        return true;
    }

    async Task Execute()
    {
        var info = new ProcessStartInfo("rxvm.exe")
        {
            UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true,
            StandardOutputEncoding = Encoding.UTF8,
            ArgumentList = { Path.Combine(AppContext.BaseDirectory, "nepm.rxbin"), "-a", command.Text }
        };
        using var vm = Process.Start(info)!;
        var output = vm.StandardOutput.ReadToEndAsync();
        using var timer = new CancellationTokenSource(TimeSpan.FromSeconds(5));
        try { await vm.WaitForExitAsync(timer.Token); }
        catch (OperationCanceledException) { vm.Kill(); throw new TimeoutException("rxvm timed out"); }
        if (vm.ExitCode != 0) throw new InvalidOperationException("Check rxvm and nepm.rxbin");
        command.Text = "";
        text.Focus(FocusState.Programmatic);
        await Dispatch((await output).TrimEnd('\r', '\n'));
    }

    async Task Dispatch(string reply)
    {
        var parts = reply.Split(' ', 2);
        string arg = parts.Length == 2 ? parts[1] : "";
        string source = text.Text;
        int pos = text.SelectionStart;
        switch (parts[0])
        {
            case "new": new Editor().Activate(); break;
            case "open":
                if (arg.Length == 0)
                {
                    var picker = new FileOpenPicker();
                    WinRT.Interop.InitializeWithWindow.Initialize(picker, Handle);
                    picker.FileTypeFilter.Add("*");
                    var item = await picker.PickSingleFileAsync();
                    if (item == null) return;
                    arg = item.Path;
                }
                OpenDocument(Path.GetFullPath(arg, Path.GetDirectoryName(path) ?? Environment.CurrentDirectory));
                break;
            case "save": await Save(path); break;
            case "close":
                if (dirty) await ConfirmClose();
                else { closing = true; Close(); }
                break;
            case "next":
            case "prev":
                int step = parts[0] == "next" ? 1 : -1;
                windows[(windows.IndexOf(this) + windows.Count + step) % windows.Count].Activate();
                break;
            case "find" when arg.Length > 0:
                int hit = source.IndexOf(arg, pos + text.SelectionLength, StringComparison.OrdinalIgnoreCase);
                if (hit < 0) hit = source.IndexOf(arg, StringComparison.OrdinalIgnoreCase);
                if (hit < 0) throw new ArgumentException("Text not found");
                text.Select(hit, arg.Length);
                break;
            case "line":
                if (!int.TryParse(arg, out int line) || line < 1) throw new ArgumentException("Enter a line number");
                int offset = 0;
                while (--line > 0)
                {
                    offset = source.IndexOf('\r', offset) + 1;
                    if (offset == 0) throw new ArgumentException("Line outside document");
                }
                text.Select(offset, 0);
                break;
            case "macro" when arg == "upper":
                if (text.SelectionLength == 0)
                {
                    int start = pos == 0 ? 0 : source.LastIndexOf('\r', pos - 1) + 1;
                    int end = source.IndexOf('\r', pos);
                    text.Select(start, (end < 0 ? source.Length : end) - start);
                }
                text.SelectedText = text.SelectedText.ToUpperInvariant();
                break;
            default: throw new ArgumentException(parts[0] == "error" ? arg : "Unsupported or incomplete command");
        }
    }
}
