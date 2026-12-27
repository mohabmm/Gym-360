using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

internal sealed class GetMyClientPackagesQueryHandler : IQueryHandler<GetMyClientPackagesQuery, List<SessionPackageDto>>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly IUserDisplayLookup _users;
    private readonly IGymMembershipChecker _gym;

    public GetMyClientPackagesQueryHandler(
        ISessionPackageRepository packageRepository,
        IUserDisplayLookup users,
        IGymMembershipChecker gym)
    {
        _gym = gym;
        _packageRepository = packageRepository;
        _users = users;
    }

    public async Task<Result<List<SessionPackageDto>>> Handle(GetMyClientPackagesQuery request, CancellationToken cancellationToken)
    {
        var packages = await _packageRepository.GetByTrainerAsync(
            request.GymId, request.TrainerId, cancellationToken);

        // The coach's client list only knows members on an active package, so send the
        // member's name with every package; otherwise finished packages show up nameless.
        var clients = await _gym.OnlyTheirsAsync(request.GymId, packages, cancellationToken);
        return Result.Success(await _users.WithMemberNamesAsync(clients, cancellationToken));
    }
}
