using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Windows.System;

namespace Nepm;

sealed partial class Editor
{
    readonly List<string> history = new();
    int index;
    bool shiftLegend;
    readonly SortedDictionary<int,string> bindings = new();
    readonly TextBlock pfline = new() { Visibility = Visibility.Collapsed, TextTrimming = TextTrimming.CharacterEllipsis };

    async Task KeyCommand(string op, string arg)
    {
        if (op == "retrieve")
        {
            if (arg != "" && arg != "-" && arg != "+") throw new ArgumentException("Use RETRIEVE or RETRIEVE +");
            index = Math.Clamp(index + (arg == "+" ? 1 : -1), 0, history.Count);
            await Prompt(index == history.Count ? "" : history[index]);
            return;
        }
        if (op == "keys")
        {
            var list = new TextBlock { IsTextSelectionEnabled = true, TextWrapping = TextWrapping.Wrap,
                Text = string.Join("\n", Enumerable.Range(1,24).Select(n =>
                    (n > 12 ? $"F{n} (Shift-F{n-12})" : $"F{n}") + "    " + bindings.GetValueOrDefault(n, "Unassigned"))) };
            var dialog = new ContentDialog { XamlRoot = text.XamlRoot, Title = "Function keys",
                Content = new ScrollViewer { Content = list, MaxHeight = 360 }, CloseButtonText = "Close" };
            await dialog.ShowAsync();
            return;
        }
        if (op == "key")
        {
            var fields = arg.Split('=', 2, StringSplitOptions.TrimEntries);
            string key = fields[0].ToUpperInvariant();
            int prefix = key.StartsWith("SHIFT-") ? 6 : key.StartsWith("S-") ? 2 : 0;
            key = key[prefix..];
            if (key.Length < 2 || !int.TryParse(key[1..], out int n) || n < 1 || n > (prefix == 0 ? 24 : 12) ||
                key != $"F{n}" || fields[^1].Length == 0)
                throw new ArgumentException("Use KEY F1 through KEY F24, optionally followed by = command");
            if (prefix != 0) n += 12;
            key = $"F{n}";
            if (fields.Length == 2)
            {
                if (fields[1].Equals("nop", StringComparison.OrdinalIgnoreCase)) bindings.Remove(n);
                else bindings[n] = fields[1];
            }
            status.Text = key + "    " + bindings.GetValueOrDefault(n, "Unassigned");
        }
        else if (arg.ToLowerInvariant() is "" or "normal" or "auto" or "shift")
            shiftLegend = arg.Equals("shift", StringComparison.OrdinalIgnoreCase);
        else throw new ArgumentException("Use PFLINE AUTO or PFLINE SHIFT");
        pfline.Text = string.Join("    ", bindings.Where(pair => !shiftLegend || pair.Key > 12)
            .Select(pair => $"F{pair.Key} {pair.Value}"));
        if (shiftLegend && pfline.Text.Length == 0) pfline.Text = "Shift-F1 through Shift-F12 unassigned";
        pfline.Visibility = pfline.Text.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
    }

    readonly StackPanel menuRow = new() { Orientation = Orientation.Horizontal, Spacing = 4 };

    Task Prompt(string prefix)
    {
        command.Text = prefix;
        command.Focus(FocusState.Programmatic);
        command.Select(prefix.Length, 0);
        return Task.CompletedTask;
    }

    async Task Help()
    {
        var dialog = new ContentDialog { XamlRoot = text.XamlRoot, Title = "nepm commands",
            Content = File.ReadAllText(Path.Combine(Root, "gui", "commands.txt")), CloseButtonText = "Close" };
        await dialog.ShowAsync();
    }

    readonly Dictionary<string, (MenuFlyout menu, int count)> standardMenus = new(StringComparer.OrdinalIgnoreCase);

    MenuFlyout Menu(StackPanel bar, string label)
    {
        var flyout = new MenuFlyout { Placement = FlyoutPlacementMode.BottomEdgeAlignedLeft };
        bar.Children.Add(new Button
        {
            Content = label, Flyout = flyout,
            Background = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Colors.Transparent),
            BorderThickness = new Thickness(0),
            Padding = new Thickness(10, 4, 10, 4)
        });
        return flyout;
    }

    void Item(MenuFlyout menu, string label, Func<Task> action)
    {
        var item = new MenuFlyoutItem { Text = label };
        item.Click += async (_, _) => await Run(action);
        menu.Items.Add(item);
    }

    async Task FontDialog()
    {
        var field = new TextBox { Header = "Font family", Text = preferences.Font };
        var dialog = new ContentDialog { Title = "Editor font", XamlRoot = text.XamlRoot,
            Content = field, PrimaryButtonText = "Apply", CloseButtonText = "Cancel" };
        if (await dialog.ShowAsync() == ContentDialogResult.Primary && !string.IsNullOrWhiteSpace(field.Text))
            Change(preferences with { Font = field.Text.Trim() });
    }

    Task Zoom(int delta)
    {
        Change(delta == 0 ? preferences with { Size = 15, Font = "Consolas" }
            : preferences with { Size = Math.Clamp(preferences.Size + delta, 6, 96) });
        return Task.CompletedTask;
    }

    void Controls(StackPanel bar, Grid grid)
    {
        var edit = Menu(bar, "Edit");
        void Edit(string label, Action action) => Item(edit, label, () => { action(); return Task.CompletedTask; });
        Edit("Undo", () => text.TextDocument.Undo());
        Edit("Redo", () => text.TextDocument.Redo());
        Edit("Cut", () => text.TextDocument.Selection.Cut());
        Edit("Copy", () => text.TextDocument.Selection.Copy());
        Edit("Paste", () => text.TextDocument.Selection.Paste(0));
        Item(edit, "Find", () => Prompt("f "));
        var view = Menu(bar, "View");
        Item(view, "Show/hide menu row", () => Execute("menu"));
        Item(view, "Toggle syntax", () => Dispatch("syntax"));
        Item(view, "Reload profile", () => Dispatch("syntax reload"));
        Item(view, "Font…", FontDialog);
        Item(view, "Larger", () => Zoom(1));
        Item(view, "Smaller", () => Zoom(-1));
        Item(view, "Reset font", () => Zoom(0));
        foreach (var theme in new[] { "Default", "Light", "Dark" })
            Item(view, theme == "Default" ? "Follow system" : theme, () =>
            {
                Change(preferences with { Appearance = theme });
                return Task.CompletedTask;
            });
        var palette = Menu(bar, "Palette");
        foreach (var name in Palettes.Keys)
            Item(palette, name, () =>
            {
                Change(preferences with { Palette = name });
                return Task.CompletedTask;
            });
        var macros = Menu(bar, "Macro");
        Item(macros, "Run…", () => PickMacro(false));
        Item(macros, "Link E…", () => PickMacro(true));
        Item(macros, "Uppercase", () => Dispatch("macro upper"));
        var navigation = Menu(bar, "Navigate");
        Item(navigation, "Go to line", () => Prompt("g "));
        Item(navigation, "Previous", () => Dispatch("prev"));
        Item(navigation, "Next", () => Dispatch("next"));
        Item(Menu(bar, "Help"), "Commands", Help);
        foreach (var button in bar.Children.OfType<Button>())
        {
            var flyout = (MenuFlyout)button.Flyout;
            standardMenus[(string)button.Content] = (flyout, flyout.Items.Count);
        }
        bar.Children.Add(extra);
        RenderMenus();
        void Key(VirtualKey key, Func<Task> action)
        {
            var shortcut = new KeyboardAccelerator { Key = key, Modifiers = VirtualKeyModifiers.Control };
            shortcut.Invoked += async (_, args) => { args.Handled = true; await Run(action); };
            grid.KeyboardAccelerators.Add(shortcut);
        }
        Key(VirtualKey.S, () => Save(path));
        Key(VirtualKey.O, () => Dispatch("open"));
        Key(VirtualKey.N, () => Dispatch("new"));
        Key(VirtualKey.W, () => Dispatch("close"));
        Key(VirtualKey.F, () => Prompt("f "));
        Key((VirtualKey)0xBB, () => Zoom(1)); // VK_OEM_PLUS
        Key((VirtualKey)0xBD, () => Zoom(-1)); // VK_OEM_MINUS
        Key(VirtualKey.Add, () => Zoom(1));
        Key(VirtualKey.Subtract, () => Zoom(-1));
        Key(VirtualKey.Number0, () => Zoom(0));
        grid.PreviewKeyDown += async (_, args) =>
        {
            int number = (int)args.Key - (int)VirtualKey.F1 + 1;
            if (number is >= 1 and <= 12 &&
                (Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Shift)
                 & Windows.UI.Core.CoreVirtualKeyStates.Down) != 0) number += 12;
            if (bindings.TryGetValue(number, out var action) &&
                (command.FocusState == FocusState.Unfocused || action.Split(' ')[0].Equals("retrieve", StringComparison.OrdinalIgnoreCase)))
            {
                foreach (var modifier in new[] { VirtualKey.Control, VirtualKey.Menu })
                    if ((Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(modifier)
                         & Windows.UI.Core.CoreVirtualKeyStates.Down) != 0) return;
                args.Handled = true;
                await Run(() => Execute(action, false));
            }
            else if (args.Key == VirtualKey.Escape)
            {
                args.Handled = true;
                if (command.FocusState == FocusState.Unfocused)
                {
                    command.Focus(FocusState.Programmatic);
                    command.SelectAll();
                }
                else text.Focus(FocusState.Programmatic);
            }
            else if (command.FocusState != FocusState.Unfocused && args.Key is VirtualKey.Up or VirtualKey.Down)
            {
                args.Handled = true;
                index = Math.Clamp(index + (args.Key == VirtualKey.Down ? 1 : -1), 0, history.Count);
                command.Text = index == history.Count ? "" : history[index];
                command.Select(command.Text.Length, 0);
            }
        };
    }
}
