using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>
/// One id for one row of an import sheet: the same cells give the same id at every upload, so what is
/// already in the gym is recognised instead of being added again.
/// </summary>
internal static class RowFingerprint
{
    public static Guid Of(ImportContext context, params object?[] cells)
    {
        var text = string.Join('\u001f', cells.Prepend(context.GymId).Select(AsText));
        return new Guid(SHA256.HashData(Encoding.UTF8.GetBytes(text))[..16]);
    }

    private static string AsText(object? cell) => cell switch
    {
        DateTime day => day.ToString("O", CultureInfo.InvariantCulture),
        _ => (Convert.ToString(cell, CultureInfo.InvariantCulture) ?? string.Empty).Trim().ToUpperInvariant(),
    };
}
