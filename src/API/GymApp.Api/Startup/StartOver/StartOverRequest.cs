using System.Security.Cryptography;
using System.Text;

namespace GymApp.Api.Startup.StartOver;

/// <summary>
/// Which account is meant, without writing its email in a public repository: a salted, slow
/// fingerprint of the email that only the account's own email matches.
/// </summary>
internal sealed record AccountMark(string Role, string Salt, string Fingerprint)
{
    private const int Rounds = 600_000;
    private const int Bytes = 32;

    public static AccountMark Of(string role, string email)
    {
        var salt = Convert.ToHexString(RandomNumberGenerator.GetBytes(16));
        return new AccountMark(role, salt, FingerprintOf(email, salt));
    }

    public bool Fits(StoredAccount account) =>
        account.Role == Role && FingerprintOf(account.Email, Salt) == Fingerprint;

    private static string FingerprintOf(string email, string salt) => Convert.ToHexString(Rfc2898DeriveBytes.Pbkdf2(
        Encoding.UTF8.GetBytes(email.Trim().ToLowerInvariant()), Convert.FromHexString(salt), Rounds, HashAlgorithmName.SHA256, Bytes));
}

/// <summary>An account as it is in the database.</summary>
internal sealed record StoredAccount(Guid Id, string Email, string Role);

/// <summary>
/// One member and one coach who start over: their accounts and everything tied to them are deleted,
/// so the same people can be added again as if for the first time.
/// </summary>
/// <param name="Key">Names the request; a request that was carried out is never carried out again.</param>
/// <param name="AskedAtUtc">Only accounts older than this are meant, never the new ones made after it.</param>
internal sealed record StartOverRequest(string Key, DateTime AskedAtUtc, AccountMark Member, AccountMark Coach)
{
    private static readonly TimeSpan StandsFor = TimeSpan.FromDays(1);

    /// <summary>After a day nobody is waiting for it: a database restored later keeps what its copy holds.</summary>
    public bool IsOverAt(DateTime utcNow) => utcNow > AskedAtUtc + StandsFor;
}
