using System.Security.Cryptography;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>
/// The first password of an account the gym desk makes for a member or a coach: a new random one
/// each time. It is told to the desk once, in the answer, and only its hash is kept. Never put it
/// in an event, a log or an error.
/// </summary>
public static class FirstPassword
{
    // Read out loud and typed on a phone: small letters and digits only, none that look alike
    // (0/o, 1/l/i), and no other vowels so it never spells a word.
    private const string Characters = "bcdfghjkmnpqrstvwxyz23456789";

    private const int Length = 8;

    public static string New() => RandomNumberGenerator.GetString(Characters, Length);
}
