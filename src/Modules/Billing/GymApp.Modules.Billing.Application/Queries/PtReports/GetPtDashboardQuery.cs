using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Queries.PtReports;

/// <summary>pt.owner_dashboard — trial-to-paid conversion per coach, renewals and sessions logged in [From, To).</summary>
public sealed record GetPtDashboardQuery(Guid GymId, DateTime FromUtc, DateTime ToUtc) : IQuery<PtDashboardDto>;

public sealed record PtDashboardDto(
    DateTime From,
    DateTime To,
    PtDashboardTotals Totals,
    IReadOnlyList<PtCoachRowDto> Coaches);

public sealed record PtDashboardTotals(
    int TrialsFinished,
    int TrialsConverted,
    decimal ConversionRate,
    int Renewals,
    int NewPaidPackages,
    int SessionsLogged,
    int ActiveTrials,
    int NotConvertedTrials,
    // pt.package_interest: leads waiting for the desk (0 when the flag is off).
    int PendingInterests = 0)
{
    /// <summary>
    /// Money taken for packages in the period, by the gym's own days; what was given back is not taken off.
    /// Said in every gym, also where the income pages are switched off: the till is counted against it.
    /// </summary>
    public decimal MoneyReceived { get; init; }

    /// <summary>Money given back on packages in the period, as a plain sum.</summary>
    public decimal MoneyGivenBack { get; init; }
}

public sealed record PtCoachRowDto(
    Guid TrainerId,
    string TrainerName,
    int TrialsFinished,
    int TrialsConverted,
    decimal ConversionRate,
    int Renewals,
    int NewPaidPackages,
    int SessionsLogged);
