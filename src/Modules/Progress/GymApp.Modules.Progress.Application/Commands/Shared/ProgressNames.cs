namespace GymApp.Modules.Progress.Application.Commands.Shared;

/// <summary>A choice the phone sends by name (a unit, a photo's side), read back only when it is on the list.</summary>
internal static class ProgressNames
{
    /// <summary>Null for an unknown word, and for a number: "99" parses, but as a choice that does not exist.</summary>
    public static T? Read<T>(string? name) where T : struct, Enum =>
        Enum.TryParse<T>(name, ignoreCase: true, out var value) && Enum.IsDefined(value) ? value : null;
}
