using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

internal sealed class GetSessionPackagesQueryHandler : IQueryHandler<GetSessionPackagesQuery, List<SessionPackageDto>>
{
    private readonly ISessionPackageRepository _packageRepository;

    public GetSessionPackagesQueryHandler(ISessionPackageRepository packageRepository)
    {
        _packageRepository = packageRepository;
    }

    public async Task<Result<List<SessionPackageDto>>> Handle(GetSessionPackagesQuery request, CancellationToken cancellationToken)
    {
        var packages = await LoadAsync(request, cancellationToken);

        var filteredPackages = packages.AsEnumerable();

        if (!string.IsNullOrEmpty(request.Status) && Enum.TryParse<PackageStatus>(request.Status, true, out var status))
        {
            filteredPackages = filteredPackages.Where(p => p.Status == status);
        }

        var dtos = filteredPackages.Select(MapToDto).ToList();

        return Result.Success(dtos);
    }

    private async Task<IReadOnlyList<SessionPackage>> LoadAsync(
        GetSessionPackagesQuery request, CancellationToken cancellationToken)
    {
        if (request.MemberId is { } memberId)
        {
            var ofMember = await _packageRepository.GetByMemberAsync(request.GymId, memberId, cancellationToken);
            return WithTrainer(ofMember, request.TrainerId);
        }

        if (request.TrainerId is { } trainerId)
            return await _packageRepository.GetByTrainerAsync(request.GymId, trainerId, cancellationToken);

        // No member/trainer filter: the staff "Active Packages" view lists every package in the gym.
        return await _packageRepository.GetByGymAsync(request.GymId, cancellationToken);
    }

    /// <summary>
    /// The trainer filter still applies to a member's packages. It used to be dropped once a
    /// member was given, so a coach (whose trainer filter is forced to themself) could read a
    /// member's packages with other coaches.
    /// </summary>
    private static IReadOnlyList<SessionPackage> WithTrainer(IReadOnlyList<SessionPackage> packages, Guid? trainerId) =>
        trainerId is null ? packages : packages.Where(p => p.TrainerId == trainerId).ToList();

    private static SessionPackageDto MapToDto(SessionPackage p) => new(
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
        p.IsTrial);
}
