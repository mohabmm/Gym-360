using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

internal sealed class GetSessionPackagesQueryHandler : IQueryHandler<GetSessionPackagesQuery, List<SessionPackageDto>>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly IUserDisplayLookup _users;
    private readonly IGymMembershipChecker _gym;
    private readonly PackageMoneyLookup _money;

    public GetSessionPackagesQueryHandler(
        ISessionPackageRepository packageRepository,
        IUserDisplayLookup users,
        IGymMembershipChecker gym,
        PackageMoneyLookup money)
    {
        _money = money;
        _packageRepository = packageRepository;
        _users = users;
        _gym = gym;
    }

    public async Task<Result<List<SessionPackageDto>>> Handle(GetSessionPackagesQuery request, CancellationToken cancellationToken)
    {
        var packages = await LoadAsync(request, cancellationToken);

        var filteredPackages = packages.AsEnumerable();

        if (!string.IsNullOrEmpty(request.Status) && Enum.TryParse<PackageStatus>(request.Status, true, out var status))
        {
            filteredPackages = filteredPackages.Where(p => p.Status == status);
        }

        if (request.MemberId is null)
            filteredPackages = await _gym.OnlyTheirsAsync(request.GymId, filteredPackages, cancellationToken);

        var listed = filteredPackages.ToList();
        return Result.Success(request.WithMoney
            ? await WithMoneyAsync(listed, request.OnlyOwed, cancellationToken)
            : await _users.WithNamesAsync(listed, cancellationToken));
    }

    private async Task<List<SessionPackageDto>> WithMoneyAsync(
        List<SessionPackage> packages, bool onlyOwed, CancellationToken cancellationToken)
    {
        var money = await _money.OfAsync(packages, cancellationToken);
        var listed = onlyOwed ? packages.Where(p => money[p.Id].IsOwed).ToList() : packages;

        return (await _users.WithNamesAsync(listed, cancellationToken))
            .Select(p => p with { PaidAmount = money[p.Id].Paid, MoneyState = money[p.Id].State.ToString() })
            .ToList();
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
}
