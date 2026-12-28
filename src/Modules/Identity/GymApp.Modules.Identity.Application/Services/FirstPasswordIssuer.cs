using GymApp.Modules.Identity.Application.Contracts;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>A first password: the text the desk is told, and the hash that is kept.</summary>
internal sealed record IssuedPassword(string Text, string Hash)
{
    /// <summary>Never the password itself: this text can reach a log.</summary>
    public override string ToString() => nameof(IssuedPassword);
}

/// <summary>Makes the first password of somebody the desk adds, or gives a new one to.</summary>
internal sealed class FirstPasswordIssuer
{
    private readonly FirstPasswordPolicy _policy;
    private readonly IPasswordHasher _hasher;

    public FirstPasswordIssuer(FirstPasswordPolicy policy, IPasswordHasher hasher)
    {
        _policy = policy;
        _hasher = hasher;
    }

    public async Task<IssuedPassword> IssueAsync(CancellationToken cancellationToken)
    {
        var text = await _policy.NextAsync(cancellationToken);
        return new IssuedPassword(text, _hasher.Hash(text));
    }
}
