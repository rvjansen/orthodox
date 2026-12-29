using Microsoft.UI.Text;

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
