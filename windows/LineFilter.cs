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
    [DllImport(Library)] static extern IntPtr hex_edit(byte[] source, int row, int column, int digit);
    [DllImport(Library)] static extern IntPtr text_flow(byte[] request, byte[] source, ref int point, int utf16);

    void EditParagraph(string request)
    {
        if (visibility.Length != 0) throw new ArgumentException("Leave the preview before editing lines");
        var doc = text.TextDocument;
        string original = Plain();
        int point = Math.Min(original.Length, doc.Selection.StartPosition);
        string reply = Marshal.PtrToStringUTF8(text_flow(Bytes(request), Bytes(original), ref point, 1))!;
        if (!reply.StartsWith('T')) throw new ArgumentException(reply.Length > 0 ? reply[1..] : "Use TS or TF");
        if (reply[1..] != original)
            doc.GetRange(0, original.Length).SetText(TextSetOptions.None, reply[1..]);
        Select(point, 0);
    }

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

    void OverwriteHex(int digit)
    {
        if (busy || visibility != "HEX") return;
        var prefix = preview.Text[..preview.SelectionStart];
        int row = prefix.Count(c => c == '\r');
        int col = prefix.Length - prefix.LastIndexOf('\r') - 1;
        string original = Plain();
        string reply = Marshal.PtrToStringUTF8(hex_edit(Bytes(original), row+1, col+1, digit))!;
        if (reply[0] == 'E') { status.Text = reply[1..]; return; }
        string replacement = reply[1..];
        if (replacement != original)
        {
            ClearFilter();
            text.TextDocument.GetRange(0, original.Length).SetText(TextSetOptions.None, replacement);
        }
        ShowFilter("HEX", row, col+1);
    }

    void ShowFilter(string value, int row = -1, int col = 0)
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
        int offset = 0;
        if (value == "HEX")
        {
            var lines = preview.Text.Split('\r');
            if (row < 0)
            {
                int pos = Math.Clamp(text.TextDocument.Selection.StartPosition, 0, filterSource.Length);
                row = filterSource[..pos].Count(c => c == '\r') * 3 + 1;
            }
            row = Math.Min(row, lines.Length-1);
            offset = lines.Take(row).Sum(line => line.Length+1) + Math.Min(col, Math.Max(0, lines[row].Length-1));
        }
        preview.Select(offset, 0);
        preview.Focus(FocusState.Programmatic);
        status.Text = value == "HEX" ? "HEX    Overtype a digit    HEX OFF to exit" : "Filtered    RESET to edit";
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
