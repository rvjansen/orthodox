using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using System.Runtime.InteropServices;
using System.Text;
using Windows.ApplicationModel.DataTransfer;

namespace Nepm;

sealed partial class Editor
{
    [DllImport(Library)] static extern IntPtr line_filter(byte[] request, byte[] source, byte[] mask, int first, int last);
    [DllImport(Library)] static extern IntPtr line_preview(byte[] source, byte[] mask);
    readonly TextBox preview = new() { AcceptsReturn = true, IsReadOnly = true,
        TextWrapping = TextWrapping.NoWrap, Visibility = Visibility.Collapsed };
    string visibility = "";
    string filterSource = "";

    void ClearFilter()
    {
        if (visibility.Length == 0) return;
        visibility = "";
        filterSource = "";
        status.Text = "";
        preview.Visibility = Visibility.Collapsed;
        text.Visibility = Visibility.Visible;
        text.Focus(FocusState.Programmatic);
    }

    void FindLiteral(string source, string arg, int start)
    {
        int hit = source.IndexOf(arg, start, StringComparison.OrdinalIgnoreCase);
        if (hit < 0) hit = source.IndexOf(arg, StringComparison.OrdinalIgnoreCase);
        if (hit < 0) throw new ArgumentException("Text not found");
        Select(hit, arg.Length);
    }

    static byte[] Bytes(string value) => Encoding.UTF8.GetBytes(value + "\0");

    void ShowFilter(string value)
    {
        if (value.Length == 0) { ClearFilter(); return; }
        filterSource = Plain();
        var source = Bytes(filterSource);
        visibility = value;
        preview.Text = Marshal.PtrToStringUTF8(line_preview(source, Bytes(value)))!.Replace('\n', '\r');
        preview.FontFamily = text.FontFamily;
        preview.FontSize = text.FontSize;
        text.Visibility = Visibility.Collapsed;
        preview.Visibility = Visibility.Visible;
        preview.Select(0, 0);
        preview.Focus(FocusState.Programmatic);
        status.Text = "Filtered    RESET to edit";
    }

    bool FilterLines(string request)
    {
        var original = Plain();
        var source = Bytes(original);
        var selection = text.TextDocument.Selection;
        bool active = visibility.Length != 0;
        var displayed = active ? preview.Text : original;
        int start = active ? preview.SelectionStart : selection.StartPosition;
        int end = active ? start + preview.SelectionLength : selection.EndPosition;
        int Row(int offset) => 1 + displayed[..Math.Clamp(offset, 0, displayed.Length)]
            .Replace("\r\n", "\r").Count(c => c == '\r' || c == '\n');
        if (active && start == end && request.StartsWith("mark ", StringComparison.OrdinalIgnoreCase))
            throw new ArgumentException("Select lines first");
        string reply;
        try
        {
            reply = Marshal.PtrToStringUTF8(line_filter(Bytes(request), source, Bytes(visibility),
                Row(start), Row(Math.Max(start, end - 1))))!;
        }
        catch (DllNotFoundException) { return false; }
        if (reply.Length == 0) return false;
        string value = reply[1..];
        switch (reply[0])
        {
            case 'E': throw new ArgumentException(value);
            case 'V':
                ShowFilter(value);
                break;
            case 'C':
                var data = new DataPackage();
                data.SetText(value);
                Clipboard.SetContent(data);
                break;
            case 'R': ClearFilter(); break;
            case 'T':
            case 'D':
                string retained = reply[0] == 'T' ? visibility : "";
                ClearFilter();
                text.TextDocument.GetRange(0, original.Length).SetText(TextSetOptions.None, value);
                ShowFilter(retained);
                break;
            case 'L': FindLiteral(original, value, end); break;
        }
        return true;
    }
}
