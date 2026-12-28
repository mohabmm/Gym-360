using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>A first password: the text the desk is told, and the hash that is kept.</summary>
internal sealed record IssuedPassword(string Text, string Hash)
{
    /// <summary>Never the password itself: this text can reach a log.</summary>
    public override string ToString() => nameof(IssuedPassword);
}

/// <summary>Makes the first password of a new account, and the new one of somebody who lost theirs.</summary>
internal sealed class FirstPasswordIssuer
{
    private readonly FirstPasswordPolicy _policy;
    private readonly IPasswordHasher _hasher;

    public FirstPasswordIssuer(FirstPasswordPolicy policy, IPasswordHasher hasher)
    {
        _policy = policy;
        _hasher = hasher;
    }

    /// <summary>For a brand-new account: the shared one, or one of their own, as the super admin's switch says.</summary>
    public async Task<IssuedPassword> ForNewAccountAsync(CancellationToken cancellationToken) =>
        Hashed(await _policy.NextAsync(cancellationToken));

    /// <summary>For an account in use: always a random one, never the shared one everybody knows.</summary>
    public IssuedPassword OneOfTheirOwn() => Hashed(FirstPassword.New());

    private IssuedPassword Hashed(string text) => new(text, _hasher.Hash(text));
}
