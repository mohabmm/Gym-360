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

        var correctedBy = await WhoCorrectedAsync(shown, cancellationToken);
        var byId = shown.ToDictionary(p => p.Id);

        return (await _users.WithNamesAsync(shown, cancellationToken))
            .Select(p => WithCorrections(p, byId[p.Id], correctedBy) with
            {
                PaidAmount = money[p.Id].Paid,
                AmountDue = money[p.Id].Due,
                ForgivenAmount = money[p.Id].Forgiven,
                MoneyState = money[p.Id].State.ToString(),
                GivenBackAmount = money[p.Id].GivenBack,
                CoachLeft = gone.Contains(p.TrainerId),
            })
            .ToList();
    }

    private static SessionPackageDto WithCorrections(
        SessionPackageDto shown, SessionPackage package, IReadOnlyDictionary<Guid, UserDisplay> staff)
    {
        string? NameOf(Guid? id) => id is { } known ? staff.GetValueOrDefault(known)?.FullName : null;
        return shown with
        {
            TakenValue = package.ValueOfSessionsTaken,
            CancelledByName = NameOf(package.CancelledBy),
            CancelReason = package.CancelReason,
            PriceBefore = package.PriceBefore,
            PriceCorrectedByName = NameOf(package.PriceCorrectedBy),
            PriceCorrectionReason = package.PriceCorrectionReason,
            PriceCorrectedAt = package.PriceCorrectedAt,
        };
    }

    private async Task<IReadOnlyDictionary<Guid, UserDisplay>> WhoCorrectedAsync(
        IEnumerable<SessionPackage> packages, CancellationToken cancellationToken)
    {
        var staff = packages.SelectMany(p => new[] { p.CancelledBy, p.PriceCorrectedBy }).OfType<Guid>().Distinct().ToList();
        return staff.Count == 0
            ? new Dictionary<Guid, UserDisplay>()
            : await _users.GetDisplayNamesAsync(staff, cancellationToken);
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
