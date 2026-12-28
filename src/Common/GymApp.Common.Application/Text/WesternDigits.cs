using System.Globalization;

namespace GymApp.Common.Application.Text;

/// <summary>
/// Numbers as an Arabic keyboard types them, «٦٨٫٥» and «١٬٢٠٠», in the digits we keep. Right-to-left
/// text also carries invisible direction marks; they are dropped.
/// </summary>
public static class WesternDigits
{
    public static string In(string text) =>
        string.Concat(text.Where(c => !char.IsControl(c) && char.GetUnicodeCategory(c) != UnicodeCategory.Format).Select(Western)).Trim();

    private static char Western(char c) => c switch
    {
        '٫' => '.',
        '٬' or '،' => ',',
        _ when char.IsDigit(c) => (char)('0' + (int)char.GetNumericValue(c)),
        _ => c,
    };
}
