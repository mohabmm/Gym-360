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
        var names = await _users.GetDisplayNamesAsync(
            packages.Select(p => p.MemberId).Distinct(), cancellationToken);

        var dtos = packages.Select(p => new SessionPackageDto(
            p.Id,
            p.GymId,
            p.TrainerId,
            p.MemberId,
            p.TemplateId,
            p.Name,
            p.TotalSessions,
            p.RemainingSessions,
            p.PricePerSession.Amount,
            p.TotalPrice.Amount,
            p.PricePerSession.Currency,
            p.Status.ToString(),
            p.ExpiresAt,
            p.UsageHistory.Select(u => new PackageUsageDto(
                u.Id,
                u.SessionId,
                u.UsedAt,
                u.UsageType.ToString())).ToList(),
            p.AssignedBy,
            p.CreatedAt,
            p.IsTrial,
            names.TryGetValue(p.MemberId, out var member) ? member.FullName : null)).ToList();

        return Result.Success(dtos);
    }
}
