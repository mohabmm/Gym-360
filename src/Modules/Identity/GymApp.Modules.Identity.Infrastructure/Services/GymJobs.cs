using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class GymJobs : IGymJobs
{
    private readonly IUserRepository _users;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IUserLockoutCache _access;

    public GymJobs(IUserRepository users, IIdentityUnitOfWork unitOfWork, IUserLockoutCache access)
    {
        _users = users;
        _unitOfWork = unitOfWork;
        _access = access;
    }

    public async Task EndAsync(Guid gymId, Guid userId, DateTime leftAtUtc, CancellationToken cancellationToken = default)
    {
        var person = await _users.GetByIdWithRefreshTokensAsync(userId, cancellationToken);
        if (person is null || !person.EndJobAt(gymId, leftAtUtc))
            return;

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        await _access.ForgetGymAsync(userId, gymId, cancellationToken);
    }

    public async Task<bool> HasWorkedAtAsync(Guid gymId, Guid userId, CancellationToken cancellationToken = default)
    {
        var person = await _users.GetByIdAsync(userId, cancellationToken);
        return person is not null
            && person.GymMemberships.Any(m => m.GymId == gymId && (m.Role is UserRole.GymStaff or UserRole.Trainer));
    }
}
