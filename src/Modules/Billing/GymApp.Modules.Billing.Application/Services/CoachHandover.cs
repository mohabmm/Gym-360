using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>
/// A member whose coach left the gym is given another coach. The sessions she still has with the one
/// who left go to the new coach: before, she read "10 left" while her new coach had none to train.
/// </summary>
internal sealed class CoachHandover
{
    private readonly ISessionPackageRepository _packages;
    private readonly IRemovedTrainerLookup _removedCoaches;

    public CoachHandover(ISessionPackageRepository packages, IRemovedTrainerLookup removedCoaches)
    {
        _packages = packages;
        _removedCoaches = removedCoaches;
    }

    public async Task MoveSessionsLeftAsync(PackageParticipants to, CancellationToken cancellationToken)
    {
        var withOthers = (await _packages.GetByMemberAsync(to.GymId, to.MemberId, cancellationToken))
            .Where(p => p.Status == PackageStatus.Active && p.TrainerId != to.TrainerId);

        foreach (var package in withOthers)
        {
            if (!await _removedCoaches.IsRemovedAsync(to.GymId, package.TrainerId, cancellationToken))
                continue;

            // Read again to change it: the list above is read-only, and only the coach is written.
            var kept = await _packages.GetByIdAsync(package.Id, cancellationToken);
            kept?.HandOverTo(to.TrainerId);
        }
    }
}
