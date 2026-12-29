using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Queries.PtReports;

/// <summary>What the dashboard says beside the coaches' numbers: the money of packages, and who is waiting to be called.</summary>
internal sealed class PtDashboardExtras
{
    private readonly IPaymentRepository _payments;
    private readonly IPackageInterestRepository _interests;
    private readonly IFeatureFlagService _featureFlags;

    public PtDashboardExtras(IPaymentRepository payments, IPackageInterestRepository interests, IFeatureFlagService featureFlags)
    {
        _payments = payments;
        _interests = interests;
        _featureFlags = featureFlags;
    }

    public async Task<PtDashboardTotals> AddToAsync(
        PtDashboardTotals totals, GetPtDashboardQuery request, IReadOnlyList<SessionPackage> packages, CancellationToken cancellationToken)
    {
        var money = await _payments.GetPackageMoneyAsync(request.GymId, WholeDays(request), cancellationToken);
        return totals with
        {
            MoneyReceived = money.Received,
            MoneyGivenBack = money.GivenBack,
            PendingInterests = await PendingInterestsAsync(request.GymId, packages, cancellationToken),
        };
    }

    /// <summary>
    /// The till is counted by the gym's day: a period that starts in the middle of one (a phone set to
    /// another time zone) has all the money of that day.
    /// </summary>
    private static MoneyPeriod WholeDays(GetPtDashboardQuery request) =>
        new(GymCalendar.StartOfDayUtc(GymCalendar.LocalDate(request.FromUtc)), request.ToUtc);

    private async Task<int> PendingInterestsAsync(
        Guid gymId, IReadOnlyList<SessionPackage> packages, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackageInterest, cancellationToken))
            return 0;

        var interests = await _interests.GetByGymAsync(gymId, cancellationToken);
        return interests.Count(i => i.IsPendingGiven(
            PackagePurchase.PurchaseDates(packages.Where(p => p.MemberId == i.MemberId))));
    }
}
