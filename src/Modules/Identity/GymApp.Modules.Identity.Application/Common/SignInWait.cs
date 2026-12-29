namespace GymApp.Modules.Identity.Application.Common;

/// <summary>How long somebody waits after a number of wrong passwords in a row.</summary>
public static class SignInWait
{
    /// <summary>A person who mixes up two or three passwords never meets the wait.</summary>
    public const int FreeTries = 8;

    /// <summary>Tries are forgotten when none is made for this long.</summary>
    public static readonly TimeSpan Remembered = TimeSpan.FromHours(1);

    /// <summary>Never longer than five minutes: a member who forgot it is standing at the desk.</summary>
    private static readonly int[] Minutes = [1, 2, 5];

    /// <summary>Null while there are free tries left; then a minute, and longer each time.</summary>
    public static TimeSpan? After(long wrongTries) =>
        wrongTries < FreeTries
            ? null
            : TimeSpan.FromMinutes(Minutes[Math.Min(wrongTries - FreeTries, Minutes.Length - 1)]);
}
