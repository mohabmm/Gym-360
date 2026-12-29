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

    public async Task EndAsync(EndedJob job, CancellationToken cancellationToken = default)
    {
        var person = await _users.GetByIdWithRefreshTokensAsync(job.UserId, cancellationToken);
        if (person is null || !person.EndJobAt(job.GymId, job.LeftAtUtc, RolesOf(job.Job)))
            return;

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        await _access.ForgetGymAsync(job.UserId, job.GymId, cancellationToken);
    }

    private static UserRole[] RolesOf(GymJob job) =>
        job == GymJob.Coach ? [UserRole.Trainer] : [UserRole.Trainer, UserRole.GymStaff];

    public async Task<bool> HasWorkedAtAsync(Guid gymId, Guid userId, CancellationToken cancellationToken = default)
    {
        var person = await _users.GetByIdAsync(userId, cancellationToken);
        return person is not null
            && person.GymMemberships.Any(m => m.GymId == gymId && (m.Role is UserRole.GymStaff or UserRole.Trainer));
    }
}
