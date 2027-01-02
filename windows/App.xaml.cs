using Microsoft.UI.Text;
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
    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        var editor = new Editor();
        editor.Activate();
        if (Environment.GetCommandLineArgs().Contains("--smoke"))
        {
            UnhandledException += (_, error) => File.AppendAllText(Editor.SmokeLog,
                $"Unhandled WinUI exception: {error.Message} {error.Exception}\n");
            editor.DispatcherQueue.TryEnqueue(async () => await editor.Smoke());
        }
    }
}

sealed partial class Editor : Window
{
    static readonly List<Editor> windows = new();
    readonly RichEditBox text = new()
    {
        AcceptsReturn = true, TextWrapping = TextWrapping.NoWrap,
        FontFamily = new FontFamily("Consolas"), FontSize = 15,
        IsSpellCheckEnabled = false, IsTextPredictionEnabled = false,
        VerticalContentAlignment = VerticalAlignment.Top
    };
    readonly TextBlock ruler = new() { IsHitTestVisible = false, TextWrapping = TextWrapping.NoWrap };
    readonly Border rulerBand = new() { Visibility = Visibility.Collapsed, IsHitTestVisible = false };
    readonly Border rulerSpace = new() { Visibility = Visibility.Collapsed };

    void Columns(string value)
    {
        string mode = value.ToLowerInvariant();
        if (mode is not ("" or "off" or "on" or "top" or "middle" or "mid"))
            throw new ArgumentException("Use COLUMNS ON, MIDDLE or OFF");
        bool enabled = mode == "" ? rulerBand.Visibility != Visibility.Visible : mode != "off";
        bool middle = mode is "mid" or "middle";
        rulerBand.Visibility = enabled ? Visibility.Visible : Visibility.Collapsed;
        rulerBand.Opacity = middle ? 0.88 : 1;
        rulerBand.VerticalAlignment = middle ? VerticalAlignment.Center : VerticalAlignment.Top;
        rulerSpace.Visibility = enabled && !middle ? Visibility.Visible : Visibility.Collapsed;
        Grid.SetRow(rulerBand, Grid.GetRow(middle ? text : rulerSpace));
        UpdateColumns();
    }

    static ScrollViewer? EditorScroll(DependencyObject root)
    {
        if (root is ScrollViewer scroll) return scroll;
        for (int i = 0; i < VisualTreeHelper.GetChildrenCount(root); ++i)
            if (EditorScroll(VisualTreeHelper.GetChild(root, i)) is ScrollViewer child) return child;
        return null;
    }

    void UpdateColumns()
    {
        if (rulerBand.Visibility != Visibility.Visible) return;
        Control active = preview.Visibility == Visibility.Visible ? preview : text;
        ruler.FontFamily = active.FontFamily;
        ruler.FontSize = active.FontSize;
        ruler.Foreground = text.Foreground;
        rulerBand.Background = text.Background;
        var sample = new TextBlock { Text = "0000000000", FontFamily = ruler.FontFamily, FontSize = ruler.FontSize };
        sample.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
        double cell = Math.Max(1, sample.DesiredSize.Width / 10);
        rulerSpace.Height = sample.DesiredSize.Height + 2;
        var viewer = EditorScroll(active);
        double shift = viewer?.HorizontalOffset ?? 0;
        int first = (int)(shift / cell);
        int start = first / 10 * 10;
        var scale = new System.Text.StringBuilder();
        for (int i = start + 10; i <= first + active.ActualWidth / cell + 20; i += 10)
        {
            string label = i.ToString();
            scale.Append("....+.....".AsSpan(0, 10 - label.Length)).Append(label);
        }
        ruler.Margin = new Thickness(active.Padding.Left + active.BorderThickness.Left - shift + first * cell, 0, 0, 0);
        ruler.Text = scale.ToString()[(first - start)..];
    }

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
            text.TextDocument.SetText(TextSetOptions.None, source.Replace("\r\n", "\r").Replace('\n', '\r'));
        }
        text.Background = new SolidColorBrush();
        text.Foreground = new SolidColorBrush();
        foreach (var state in new[] { "PointerOver", "Focused" })
        {
            text.Resources["TextControlBackground" + state] = text.Background;
            text.Resources["TextControlForeground" + state] = text.Foreground;
        }
        windows.Add(this);
        Closed += (_, _) => { closing = true; Release(); windows.Remove(this); };
        var grid = new Grid { Padding = new Thickness(6), RowSpacing = 5 };
        var bar = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 5 };
        void Add(string label, string glyph, Func<Task> action)
        {
            var button = new Button
            {
                Content = new FontIcon { Glyph = glyph, FontSize = 16 },
                Width = 34, Height = 30, Padding = new Thickness(0)
            };
            ToolTipService.SetToolTip(button, label);
            Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(button, label);
            button.Click += async (_, _) => await Run(action);
            bar.Children.Add(button);
        }
        Add("New", "\uE8A5", () => Dispatch("new"));
        Add("Open", "\uE8E5", () => Dispatch("open"));
        Add("Save", "\uE74E", () => Save(path));
        Add("Save As", "\uE792", () => Save(null));
        Add("Command", "\uE756", () => { command.Focus(FocusState.Programmatic); return Task.CompletedTask; });
        Controls(menuRow, grid);
        var footer = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 16 };
        footer.Children.Add(mode);
        footer.Children.Add(status);
        foreach (FrameworkElement child in new FrameworkElement[] { menuRow, bar, rulerSpace, text, command, footer, pfline })
        {
            Grid.SetRow(child, grid.RowDefinitions.Count);
            grid.RowDefinitions.Add(new RowDefinition { Height = child == text ? new GridLength(1, GridUnitType.Star) : GridLength.Auto });
            grid.Children.Add(child);
        }
        Grid.SetRow(preview, Grid.GetRow(text));
        grid.Children.Add(preview);
        rulerBand.Child = ruler;
        grid.Children.Add(rulerBand);
        foreach (Control surface in new Control[] { text, preview })
        {
            surface.SizeChanged += (_, _) => UpdateColumns();
            surface.Loaded += (_, _) =>
            {
                if (EditorScroll(surface) is ScrollViewer viewer)
                    viewer.ViewChanged += (_, _) => UpdateColumns();
            };
        }
        Content = grid;
        UpdateTitle();
        lastText = Plain();
        timer.Tick += (_, _) => { if (!closing) Highlight(); };
        grid.ActualThemeChanged += (_, _) => { if (!closing) Style(); };
        Style();
        text.TextChanged += (_, _) =>
        {
            if (closing) return;
            string value = Plain();
            if (value == lastText) return;
            if (value != filterSource) ClearFilter();
            lastText = value;
            dirty = true;
            UpdateTitle();
            timer.Stop();
            timer.Start();
        };
        text.SelectionChanged += (_, _) =>
        {
            if (closing || busy) return;
            int pos = Math.Min(text.TextDocument.Selection.StartPosition, lastText.Length);
            int line = 1, col = 1;
            for (int i = 0; i < pos; i++)
            {
                if (lastText[i] == '\r') { line++; col = 1; }
                else col++;
            }
            status.Text = $"Line {line}    Column {col}";
        };
        preview.PreviewKeyDown += (_, args) =>
        {
            if (visibility != "HEX" || busy) return;
            var control = Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Control);
            if ((control & Windows.UI.Core.CoreVirtualKeyStates.Down) != 0)
            {
                if (args.Key == VirtualKey.Z || args.Key == VirtualKey.Y)
                {
                    ClearFilter();
                    if (args.Key == VirtualKey.Z) text.TextDocument.Undo();
                    else text.TextDocument.Redo();
                    args.Handled = true;
                }
                return;
            }
            int key = (int)args.Key;
            if (key >= 96 && key <= 105) key -= 48; // Numeric keypad
            if (key is >= '0' and <= '9' or >= 'A' and <= 'F')
            {
                args.Handled = true;
                OverwriteHex(key);
            }
        };
        command.KeyDown += async (_, args) =>
        {
            if (args.Key != VirtualKey.Enter) return;
            args.Handled = true;
            await Run(() => Execute(command.Text));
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
            File.WriteAllText(temp, Plain().Replace("\r\n", "\r").Replace('\n', '\r').Replace("\r", newline), new UTF8Encoding(bom, true));
            if (File.Exists(target)) File.Replace(temp, target, null);
            else File.Move(temp, target);
        }
        finally { File.Delete(temp); }
        path = target;
        Reload();
        dirty = false;
        UpdateTitle();
        status.Text = "Saved " + target;
        return true;
    }

    static async Task<(int Code, string Output)> ShellOutput(string line, string? directory)
    {
        if (line.Length == 0) throw new ArgumentException("Use OS command or !command");
        var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"))
        {
            Arguments = "/d /s /c \"" + line + "\"",
            WorkingDirectory = directory ?? Environment.CurrentDirectory,
            UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true
        };
        using var child = Process.Start(info) ?? throw new IOException("Cannot start cmd.exe");
        child.StandardInput.Close();
        var output = child.StandardOutput.ReadToEndAsync();
        var errors = child.StandardError.ReadToEndAsync();
        await child.WaitForExitAsync();
        return (child.ExitCode, (await output) + (await errors));
    }

    async Task Execute(string request, bool remember = true)
    {
        request = request.Trim();
        if (request.Length == 0) return;
        var tokens = request.Split(' ', 2);
        var op = tokens[0].ToLowerInvariant();
        if (remember && op != "retrieve")
        {
            history.Add(request);
            index = history.Count;
        }
        command.Text = "";
        text.Focus(FocusState.Programmatic);
        if (op == "os" || request.StartsWith('!'))
        {
            status.Text = "Running OS command…";
            var (code, shellOutput) = await ShellOutput(request[(op == "os" ? 2 : 1)..].Trim(),
                Path.GetDirectoryName(path));
            status.Text = $"OS exit {code}";
            var dialog = new ContentDialog
            {
                XamlRoot = text.XamlRoot, Title = status.Text, CloseButtonText = "Close",
                Content = new ScrollViewer
                {
                    MaxHeight = 400, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
                    Content = new TextBlock { Text = shellOutput, IsTextSelectionEnabled = true,
                        FontFamily = new FontFamily("Consolas") }
                }
            };
            await dialog.ShowAsync();
            return;
        }
        if (op == "splitj" || ((op.StartsWith("ts", StringComparison.Ordinal) || op.StartsWith("tf", StringComparison.Ordinal))
            && op[2..].All(char.IsAsciiDigit)))
        {
            EditParagraph(request);
            return;
        }
        if (op is "columns" or "cols")
        {
            Columns(tokens.Length == 2 ? tokens[1].Trim() : "");
            return;
        }
        if (op is "retrieve" or "keys" or "key" or "pfline")
        {
            await KeyCommand(op, tokens.Length == 2 ? tokens[1].Trim() : "");
            return;
        }
        if (tokens[0].ToLowerInvariant() is "hex" or "all" or "x" or "exclude" or "show" or "reset" or "f" or "find" or "del" or "delete" or "mark" or "c" or "change")
        {
            if (FilterLines(request)) return;
        }
        if (linked.ContainsKey(tokens[0])) { await Macro("linked", request); return; }
        if (tokens[0].Equals("menu", StringComparison.OrdinalIgnoreCase))
        {
            Change(preferences with { Menus = !preferences.Menus });
            return;
        }
        if (tokens[0].Equals("syntax", StringComparison.OrdinalIgnoreCase))
        {
            await Dispatch(request.ToLowerInvariant());
            return;
        }
        var info = new ProcessStartInfo("rxvm.exe")
        {
            UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true,
            StandardOutputEncoding = Encoding.UTF8,
            ArgumentList = { Path.Combine(AppContext.BaseDirectory, "nepm.rxbin"), "-a", request }
        };
        using var vm = Process.Start(info)!;
        var output = vm.StandardOutput.ReadToEndAsync();
        using var timer = new CancellationTokenSource(TimeSpan.FromSeconds(5));
        try { await vm.WaitForExitAsync(timer.Token); }
        catch (OperationCanceledException) { vm.Kill(); throw new TimeoutException("rxvm timed out"); }
        if (vm.ExitCode != 0) throw new InvalidOperationException("Check rxvm and nepm.rxbin");
        var reply = (await output).TrimEnd('\r', '\n');
        if (reply.StartsWith("error ") && IsMacro(tokens[0])) await Macro("macro", request);
        else await Dispatch(reply);
    }

    async Task Dispatch(string reply)
    {
        var parts = reply.Split(' ', 2);
        if (parts[0] != "macro" || reply == "macro upper") ClearFilter();
        string arg = parts.Length == 2 ? parts[1] : "";
        string source = Plain();
        var selection = text.TextDocument.Selection;
        int pos = selection.StartPosition;
        int length = selection.EndPosition - pos;
        switch (parts[0])
        {
            case "syntax":
                enabled = arg switch
                {
                    "" => !enabled, "off" => false, "on" or "reload" => true,
                    _ => throw new ArgumentException("Use syntax on, off or reload")
                };
                Reload();
                break;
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
                OpenDocument(Resolve(arg));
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
                FindLiteral(source, arg, pos + length);
                break;
            case "line":
                if (!int.TryParse(arg, out int line) || line < 1) throw new ArgumentException("Enter a line number");
                int offset = 0;
                while (--line > 0)
                {
                    offset = source.IndexOf('\r', offset) + 1;
                    if (offset == 0) throw new ArgumentException("Line outside document");
                }
                Select(offset, 0);
                break;
            case "macro" when arg == "upper":
                if (length == 0)
                {
                    int start = pos == 0 ? 0 : source.LastIndexOf('\r', pos - 1) + 1;
                    int end = source.IndexOf('\r', pos);
                    Select(start, (end < 0 ? source.Length : end) - start);
                }
                selection.SetText(TextSetOptions.None, selection.Text.ToUpperInvariant());
                break;
            case "link":
            case "macro":
                await Macro(parts[0], arg);
                break;
            default: throw new ArgumentException(parts[0] == "error" ? arg : "Unsupported or incomplete command");
        }
    }
}
