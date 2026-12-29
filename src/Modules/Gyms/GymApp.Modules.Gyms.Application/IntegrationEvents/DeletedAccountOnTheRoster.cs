using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>
/// Someone who deleted the account stays on the gym's list, marked, while a package of theirs runs or
/// they owe money: the desk has to call them about it. With nothing open they leave it, like a member
/// the desk takes off. The caller saves.
/// </summary>
internal sealed class DeletedAccountOnTheRoster
{
    private readonly IGymRepository _gyms;
    private readonly IOpenAccountLookup _accounts;

    public DeletedAccountOnTheRoster(IGymRepository gyms, IOpenAccountLookup accounts)
    {
        _gyms = gyms;
        _accounts = accounts;
    }

    /// <summary>Whether they are still on the list afterwards; null when they were not on it.</summary>
    public async Task<bool?> LeaveUnlessSomethingIsOpenAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        var gym = await _gyms.GetByIdAsync(gymId, cancellationToken);
        if (gym is null || !gym.MemberIds.Contains(new MemberId(memberId)))
            return null;

        if (await _accounts.HasSomethingOpenAsync(gymId, memberId, cancellationToken))
            return true;

        Leave(gym, memberId);
        return false;
    }

    private void Leave(Gym gym, Guid memberId)
    {
        gym.RemoveMember(new MemberId(memberId));
        _gyms.Update(gym);
    }
}
