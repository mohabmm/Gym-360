using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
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
    private readonly DeskPackageView _desk;

    public GetSessionPackagesQueryHandler(
        ISessionPackageRepository packageRepository,
        IUserDisplayLookup users,
        IGymMembershipChecker gym,
        DeskPackageView desk)
    {
        _desk = desk;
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

        var listed = filteredPackages.ToList();
        if (request.MemberId is not null)
            return Result.Success(await ShowAsync(request, listed, cancellationToken));

        var ofMembers = (request.ForTheDesk
            ? await _gym.OnlyListedAsync(request.GymId, listed, cancellationToken)
            : await _gym.OnlyTheirsAsync(request.GymId, listed, cancellationToken)).ToList();
        if (!request.WithWhoLeft)
            return Result.Success(await ShowAsync(request, ofMembers, cancellationToken));

        var stillHere = ofMembers.Select(p => p.MemberId).ToHashSet();
        return Result.Success((await ShowAsync(request, listed, cancellationToken))
            .Select(p => p with { MemberLeft = !stillHere.Contains(p.MemberId) })
            .ToList());
    }

    private Task<List<SessionPackageDto>> ShowAsync(
        GetSessionPackagesQuery request, List<SessionPackage> packages, CancellationToken cancellationToken) =>
        request.ForTheDesk
            ? _desk.ShowAsync(request, packages, cancellationToken)
            : _users.WithNamesAsync(packages, cancellationToken);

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
