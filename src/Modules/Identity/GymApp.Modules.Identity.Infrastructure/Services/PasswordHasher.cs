using GymApp.Modules.Identity.Application.Contracts;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class PasswordHasher : IPasswordHasher
{
    public string Hash(string password)
    {
        return BCrypt.Net.BCrypt.HashPassword(password, workFactor: 12);
    }

    // An imported member has no password until they set one with a code: BCrypt throws on an empty
    // hash, and the sign-in answered with a server error.
    public bool Verify(string password, string passwordHash)
    {
        return passwordHash.Length > 0 && BCrypt.Net.BCrypt.Verify(password, passwordHash);
    }
}
