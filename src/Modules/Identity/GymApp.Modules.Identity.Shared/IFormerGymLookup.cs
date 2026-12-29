namespace GymApp.Modules.Identity.Shared;

/// <summary>The gym of somebody whose sign-in names none any more. Implementation lives in Identity.</summary>
public interface IFormerGymLookup
{
    /// <summary>Where they last were a member; null when they never were.</summary>
    Task<Guid?> OfMemberAsync(Guid userId, CancellationToken cancellationToken = default);
}
