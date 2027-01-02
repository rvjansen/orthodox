using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Nepm;

sealed partial class Editor
{
    internal static string SmokeLog => Path.Combine(AppContext.BaseDirectory, "nepm-smoke.log");

    // Run after activation so RichEdit has a real window and text service.
    public async Task Smoke()
    {
        string log = SmokeLog;
        File.WriteAllText(log, "Starting WinUI smoke test\n");
        var dir = Directory.CreateTempSubdirectory("nepm-");
        try
        {
            static void Check(bool success, string message)
            {
                if (!success) throw new InvalidOperationException(message);
            }
            for (int i = 0; !text.IsLoaded && i < 250; i++) await Task.Delay(20);
            Check(text.IsLoaded, "Editor did not load");
            var shell = await ShellOutput("echo MiX & echo err 1>&2 & exit /b 7", dir.FullName);
            Check(shell.Code == 7 && shell.Output.Contains("MiX") && shell.Output.Contains("err"),
                  "OS command output or status");
            string beforeRuler = Plain();
            await Execute("columns on");
            Check(ruler.Text.StartsWith("....+...10") && rulerSpace.Visibility == Visibility.Visible, "Top ruler");
            await Execute("cols middle");
            Check(rulerBand.VerticalAlignment == VerticalAlignment.Center, "Middle ruler");
            await Execute("columns off");
            Check(rulerBand.Visibility == Visibility.Collapsed && Plain() == beforeRuler, "Hide ruler");
            foreach (var theme in new[] { "Light", "Dark" })
            {
                preferences = new Preferences(Appearance: theme);
                Style();
                text.UpdateLayout();
                var border = (Border)((FrameworkElement)VisualTreeHelper.GetChild(text, 0)).FindName("BorderElement");
                foreach (var state in new[] { "PointerOver", "Focused", "Normal" })
                {
                    Check(VisualStateManager.GoToState(text, state, false), state);
                    await Task.Delay(50);
                    Check(border?.Background is SolidColorBrush brush && brush.Color.Equals(colors[15]),
                          $"{theme} editor background changed in {state}");
                }
            }
            preferences = new Preferences();
            Style();
            Check(Plain().Length == 0, "Empty document");
            const string sample = "say '😀'\rsay 'café'\r";
            text.TextDocument.SetText(TextSetOptions.None, sample);
            await Dispatch("syntax reload");
            Check(Plain() == sample, "Highlighting changed text");
            Check(mode.Text == "REXX", "Missing scanner or keyword tables");
            Check(text.TextDocument.GetRange(0, 3).CharacterFormat.ForegroundColor.Equals(colors[12]),
                  "REXX keyword was not coloured");
            await Dispatch("syntax off");
            Check(text.TextDocument.GetRange(0, 3).CharacterFormat.ForegroundColor.Equals(colors[0]),
                  "Syntax off did not clear formatting");
            await Dispatch("line 2");
            await Dispatch("find CAFÉ");
            Check(text.TextDocument.Selection.Text == "café", "Unicode find");
            await Dispatch("macro upper");
            string target = Path.Combine(dir.FullName, "sample.rexx");
            await Save(target);
            Check(File.ReadAllText(target) == "say '😀'\r\nsay 'CAFÉ'\r\n", "UTF-8 save");
            if (File.Exists(Path.Combine(AppContext.BaseDirectory, "nepm-helper.exe")))
            {
                await Macro("link", Path.Combine(Root, "macros", "lines.e"));
                await Dispatch("line 1");
                await Execute("duplicate");
                Check(Plain().StartsWith("say '😀'\rsay '😀'\r"), "Linked E command");
            }
            text.TextDocument.SetText(TextSetOptions.None, "skip\rO'Brien\rwarn");
            await Execute("X ALL");
            await Execute("F 'O'Brien' ALL");
            await Execute("F \"warn\" ALL");
            Check(visibility == "-++", "Quoted find");
            await Execute("CHANGE 'a' 'A' ALL NX");
            Check(Plain() == "skip\rO'Brien\rwArn" && visibility == "-++", "Visible change");
            await Execute("C /A/a/*e");
            await Execute("DEL ALL X");
            Check(Plain() == "O'Brien\rwarn", "Delete excluded lines");
            if (File.Exists(Path.Combine(AppContext.BaseDirectory, "nepm-helper.exe")))
            {
                await Macro("link", Path.Combine(Root, "macros", "filter.e"));
                await Execute("showmatches warn");
                Check(visibility == "-+", "E filter preview");
                await Execute("keeponlyvisible");
                Check(Plain() == "warn" && visibility == "", "E delete excluded");
            }
            text.TextDocument.SetText(TextSetOptions.None, "ABC\rxyz");
            Select(0, 0);
            await Execute("HEX ON");
            Check(preview.Text == "ABC\r444\r123\rxyz\r777\r89A", "Hex rows");
            OverwriteHex('6');
            Check(Plain() == "aBC\rxyz", "Hex overwrite");
            await Execute("HEX");
            Check(visibility == "", "Hex toggle");
            await Execute("KEY F12 = retrieve");
            await Execute("KEY F11 = retrieve +");
            await Execute("KEY F5");
            await Execute("KEY F6");
            await Execute(bindings[12], false);
            Check(command.Text == "KEY F6" && pfline.Text.Contains("F12 retrieve"), "Retrieve command");
            await Execute(bindings[12], false);
            Check(command.Text == "KEY F5", "Previous command");
            await Execute(bindings[11], false);
            Check(command.Text == "KEY F6", "Next command");
            await Execute("KEY SHIFT-F1 = retrieve");
            await Execute("KEY S-F12 = retrieve +");
            await Execute("PFLINE SHIFT");
            Check(bindings[13] == "retrieve" && bindings[24] == "retrieve +", "Shifted aliases");
            Check(pfline.Text == "F13 retrieve    F24 retrieve +", "Shifted legend");
            text.TextDocument.SetText(TextSetOptions.None, "one two\rthree\r\rfour");
            Select(3, 0);
            await Execute("SPLITJ");
            Check(Plain() == "one\r two\rthree\r\rfour" && text.TextDocument.Selection.StartPosition == 3, "Split in place");
            await Execute("SPLITJ");
            Check(Plain() == "one two\rthree\r\rfour" && text.TextDocument.Selection.StartPosition == 3, "Join in place");
            await Execute("TS0");
            Check(Plain() == "one\rtwo\rthree\r\rfour" && text.TextDocument.Selection.StartPosition == 4, "Text split");
            await Execute("TF12");
            Check(Plain() == "one\rtwo three\r\rfour", "Text flow");
            File.AppendAllText(log, "WinUI smoke test passed\n");
            Environment.ExitCode = 0;
        }
        catch (Exception error)
        {
            Environment.ExitCode = 1;
            Console.Error.WriteLine(error);
            File.AppendAllText(log, error.ToString());
        }
        finally
        {
            dir.Delete(true);
            closing = true;
            timer.Stop();
            // Let outstanding RichEdit notifications drain before destroying the window.
            if (!DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, () => Close()))
                throw new InvalidOperationException("Could not queue smoke window close");
        }
    }
}
