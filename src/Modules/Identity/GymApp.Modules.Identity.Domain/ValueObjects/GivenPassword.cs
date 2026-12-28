namespace GymApp.Modules.Identity.Domain.ValueObjects;

/// <summary>A password somebody else gave a person: its hash, who gave it, and at which gym (none for the super admin).</summary>
public sealed record GivenPassword
{
    public required string Hash { get; init; }
    public required Guid GivenBy { get; init; }
    public Guid? GymId { get; init; }

    /// <summary>Never the hash: this text can reach a log.</summary>
    public override string ToString() => nameof(GivenPassword);
}
