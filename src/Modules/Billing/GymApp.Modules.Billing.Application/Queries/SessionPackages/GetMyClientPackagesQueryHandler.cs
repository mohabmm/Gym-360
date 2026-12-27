using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

internal sealed class GetMyClientPackagesQueryHandler : IQueryHandler<GetMyClientPackagesQuery, List<SessionPackageDto>>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly IUserDisplayLookup _users;

    public GetMyClientPackagesQueryHandler(
        ISessionPackageRepository packageRepository,
        IUserDisplayLookup users)
    {
        _packageRepository = packageRepository;
        _users = users;
    }

    public async Task<Result<List<SessionPackageDto>>> Handle(GetMyClientPackagesQuery request, CancellationToken cancellationToken)
    {
        var packages = await _packageRepository.GetByTrainerAsync(
            request.GymId, request.TrainerId, cancellationToken);

        // The coach's client list only knows members on an active package, so send the
        // member's name with every package; otherwise finished packages show up nameless.
        return Result.Success(await _users.WithMemberNamesAsync(packages, cancellationToken));
    }
}
