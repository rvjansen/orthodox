using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Nepm;

sealed partial class Editor
{
    // Run after activation so RichEdit has a real window and text service.
    public async Task Smoke()
    {
        var dir = Directory.CreateTempSubdirectory("nepm-");
        try
        {
            static void Check(bool success, string message)
            {
                if (!success) throw new InvalidOperationException(message);
            }
            for (int i = 0; !text.IsLoaded && i < 250; i++) await Task.Delay(20);
            Check(text.IsLoaded, "Editor did not load");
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
            Environment.ExitCode = 0;
        }
        catch (Exception error)
        {
            Console.Error.WriteLine(error);
            Environment.ExitCode = 1;
        }
        finally
        {
            dir.Delete(true);
            closing = true;
            Close();
        }
    }
}
