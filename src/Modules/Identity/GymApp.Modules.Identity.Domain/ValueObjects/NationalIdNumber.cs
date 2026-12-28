namespace GymApp.Modules.Identity.Domain.ValueObjects;

/// <summary>A National ID as somebody typed or imported it.</summary>
internal static class NationalIdNumber
{
    /// <summary>Without the spaces around it; null when nothing was typed.</summary>
    public static string? Read(string? typed) => string.IsNullOrWhiteSpace(typed) ? null : typed.Trim();
}
