namespace GymApp.Modules.Scheduling.Application.Contracts;

/// <summary>Which package counted each session. Sessions no package counted are not in the answer.</summary>
public interface ISessionPackageLookup
{
    Task<IReadOnlyDictionary<Guid, Guid>> PackagesOfAsync(
        IReadOnlyCollection<Guid> sessionIds, CancellationToken cancellationToken = default);
}
