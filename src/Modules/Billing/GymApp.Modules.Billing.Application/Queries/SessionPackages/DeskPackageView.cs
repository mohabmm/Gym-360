using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

/// <summary>
/// Packages as the desk sees them: with what was paid of each, and, for one member, whether the coach
/// is still in the gym. A coach gets neither.
/// </summary>
internal sealed class DeskPackageView
{
    private readonly PackageMoneyLookup _money;
    private readonly IRemovedTrainerLookup _removedCoaches;
    private readonly IUserDisplayLookup _users;

    public DeskPackageView(PackageMoneyLookup money, IRemovedTrainerLookup removedCoaches, IUserDisplayLookup users)
    {
        _money = money;
        _removedCoaches = removedCoaches;
        _users = users;
    }

    public async Task<List<SessionPackageDto>> ShowAsync(
        GetSessionPackagesQuery asked, List<SessionPackage> packages, CancellationToken cancellationToken)
    {
        var money = await _money.OfAsync(packages, cancellationToken);
        var shown = asked.OnlyOwed ? packages.Where(p => money[p.Id].IsOwed).ToList() : packages;
        var gone = asked.MemberId is null ? [] : await CoachesWhoLeftAsync(shown, cancellationToken);

        return (await _users.WithNamesAsync(shown, cancellationToken))
            .Select(p => p with
            {
                PaidAmount = money[p.Id].Paid,
                MoneyState = money[p.Id].State.ToString(),
                CoachLeft = gone.Contains(p.TrainerId),
            })
            .ToList();
    }

    private async Task<HashSet<Guid>> CoachesWhoLeftAsync(List<SessionPackage> packages, CancellationToken cancellationToken)
    {
        var gone = new HashSet<Guid>();
        foreach (var (gymId, coach) in packages.Select(p => (p.GymId, p.TrainerId)).Distinct())
        {
            if (await _removedCoaches.IsRemovedAsync(gymId, coach, cancellationToken))
                gone.Add(coach);
        }

        return gone;
    }
}
