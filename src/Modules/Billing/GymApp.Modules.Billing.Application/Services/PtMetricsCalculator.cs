namespace GymApp.Modules.Billing.Application.Services;

/// <summary>How a non-trial package came to be, as far as sales counting cares.</summary>
public enum PtPackageKind
{
    /// <summary>The trainee paid for it through the app.</summary>
    Sold,

    /// <summary>Sessions the desk gave away (price 0).</summary>
    Free,

    /// <summary>Brought in from the gym's old records: sold before the gym joined, dated on the import day.</summary>
    Imported,

    /// <summary>Sold by mistake and cancelled before anybody trained: no sale at all.</summary>
    Undone
}

/// <summary>A package as the PT metrics see it.</summary>
public sealed record PtPackageFact(
    Guid PackageId,
    PtPackagePeople People,
    bool IsTrial,
    PtPackageLife Life)
{
    public Guid MemberId => People.MemberId;

    public Guid TrainerId => People.TrainerId;

    public DateTime CreatedAtUtc => Life.CreatedAtUtc;

    public DateTime? ExhaustedAtUtc => Life.ExhaustedAtUtc;

    public PtPackageKind Kind { get; init; } = PtPackageKind.Sold;

    /// <summary>The desk cancelled what was left of it, untouched or after some sessions.</summary>
    public bool WasCancelled { get; init; }
}

/// <summary>Whose package it is, and the coach it was sold with.</summary>
public sealed record PtPackagePeople(Guid MemberId, Guid TrainerId);

/// <summary>When it was sold, and when its last session was taken.</summary>
public sealed record PtPackageLife(DateTime CreatedAtUtc, DateTime? ExhaustedAtUtc);

/// <summary>One counted (or reversed) session on a package.</summary>
/// <param name="TrainerId">Who gave it; null: the coach of the package.</param>
public sealed record PtUsageFact(Guid PackageId, Guid SessionId, DateTime AtUtc, bool IsReversal, Guid? TrainerId = null);

/// <summary>From a moment, included, to another, not included.</summary>
public sealed record PtPeriod(DateTime FromUtc, DateTime ToUtc)
{
    public bool Holds(DateTime? atUtc) => atUtc >= FromUtc && atUtc < ToUtc;
}

public sealed record PtCoachMetrics(
    Guid TrainerId,
    int TrialsFinished,
    int TrialsConverted,
    decimal ConversionRate,
    int Renewals,
    int NewPaidPackages,
    int SessionsLogged);

public sealed record PtNotConvertedTrial(
    Guid PackageId,
    Guid MemberId,
    Guid TrainerId,
    DateTime TrialStartedAtUtc,
    DateTime FinishedAtUtc,
    int DaysSinceFinished,
    bool ConversionWindowClosed);

/// <summary>
/// Pure PT business rules (pt.owner_dashboard, pt.trial_end_alerts):
/// <list type="bullet">
/// <item><b>Trial finished</b>: a trial package whose last free session was used (ExhaustedAt).</item>
/// <item><b>Converted</b>: the trainee bought a paid package with any coach after the trial
/// started and no later than <see cref="ConversionWindow"/> after it finished. Credited to the trial coach.
/// Free sessions the desk gave away (price 0) are not a purchase and convert nothing, and neither is a
/// sale the desk cancelled before the first session. One cancelled later was a sale.</item>
/// <item><b>Packages sold</b>: packages the trainee paid for, created in the period, credited to the
/// coach the package is under. Free trials, free sessions the desk gave away (price 0) and packages
/// imported from the gym's old records are not sales. Coaches come back best seller first.</item>
/// <item><b>Renewal</b>: a sale to a trainee who had already bought a package (an imported one counts
/// as bought, one that was cancelled does not: the sale after it puts it right). Every other sale is a new package.</item>
/// <item><b>Sessions logged</b>: counted sessions in the period, minus reversals.</item>
/// </list>
/// </summary>
public static class PtMetricsCalculator
{
    public static readonly TimeSpan ConversionWindow = TimeSpan.FromDays(14);

    public static IReadOnlyList<PtCoachMetrics> ByCoach(
        IReadOnlyCollection<PtPackageFact> packages,
        IReadOnlyCollection<PtUsageFact> usages,
        PtPeriod period)
    {
        var paidByMember = PaidPackagesByMember(packages);
        var boughtByMember = packages.Where(p => IsBought(p) && !p.WasCancelled).ToLookup(p => p.MemberId);
        var trials = packages.Where(p => p.IsTrial && period.Holds(p.ExhaustedAtUtc)).ToLookup(p => p.TrainerId);
        var sales = packages.Where(p => IsSale(p) && period.Holds(p.CreatedAtUtc)).ToLookup(p => p.TrainerId);
        var sessions = ByWhoGaveIt(usages.Where(u => period.Holds(u.AtUtc)), packages);

        PtCoachMetrics MetricsOf(Guid coach)
        {
            var finished = trials[coach].Count();
            var converted = trials[coach].Count(t => IsConverted(t, paidByMember));
            var renewals = sales[coach].Count(p => IsRenewal(p, boughtByMember));

            return new PtCoachMetrics(
                coach,
                finished,
                converted,
                Rate(converted, finished),
                renewals,
                sales[coach].Count() - renewals,
                Math.Max(0, sessions[coach].Sum(u => u.IsReversal ? -1 : 1)));
        }

        return trials.Select(g => g.Key)
            .Concat(sales.Select(g => g.Key))
            .Concat(sessions.Select(g => g.Key))
            .Where(id => id != Guid.Empty)
            .Distinct()
            .Select(MetricsOf)
            // The owner reads this list to see who sells: most paid packages first, sessions break ties.
            .OrderByDescending(m => m.NewPaidPackages + m.Renewals)
            .ThenByDescending(m => m.SessionsLogged)
            .ToList();
    }

    /// <summary>Finished trials whose trainee has not bought a paid package (desk follow-up list).</summary>
    public static IReadOnlyList<PtNotConvertedTrial> NotConverted(IReadOnlyCollection<PtPackageFact> packages, DateTime nowUtc)
    {
        var paidByMember = PaidPackagesByMember(packages);

        return packages
            .Where(p => p.IsTrial && p.ExhaustedAtUtc.HasValue && !IsConverted(p, paidByMember, ignoreWindow: true))
            .Select(p => new PtNotConvertedTrial(
                p.PackageId,
                p.MemberId,
                p.TrainerId,
                p.CreatedAtUtc,
                p.ExhaustedAtUtc!.Value,
                (int)Math.Floor((nowUtc - p.ExhaustedAtUtc.Value).TotalDays),
                nowUtc > p.ExhaustedAtUtc.Value + ConversionWindow))
            .OrderByDescending(t => t.FinishedAtUtc)
            .ToList();
    }

    public static bool IsConverted(
        PtPackageFact trial,
        IReadOnlyDictionary<Guid, List<PtPackageFact>> paidByMember,
        bool ignoreWindow = false)
    {
        if (!paidByMember.TryGetValue(trial.MemberId, out var paid))
            return false;

        var deadline = trial.ExhaustedAtUtc is { } end && !ignoreWindow ? end + ConversionWindow : DateTime.MaxValue;
        return paid.Any(p => p.CreatedAtUtc >= trial.CreatedAtUtc && p.CreatedAtUtc <= deadline);
    }

    /// <summary>Sessions under the coach who gave them; when that is not written, under the package's coach.</summary>
    private static ILookup<Guid, PtUsageFact> ByWhoGaveIt(IEnumerable<PtUsageFact> usages, IEnumerable<PtPackageFact> packages)
    {
        var coachOfPackage = packages.ToDictionary(p => p.PackageId, p => p.TrainerId);
        return usages.ToLookup(u => u.TrainerId ?? coachOfPackage.GetValueOrDefault(u.PackageId));
    }

    /// <summary>The trainee paid for it, in the app or before the import.</summary>
    private static bool IsBought(PtPackageFact package) => PackagePurchase.IsPurchase(package);

    /// <summary>A sale the app saw happen: paid for, and not carried over by an import.</summary>
    private static bool IsSale(PtPackageFact package) => !package.IsTrial && package.Kind == PtPackageKind.Sold;

    private static bool IsRenewal(PtPackageFact package, ILookup<Guid, PtPackageFact> boughtByMember) =>
        boughtByMember[package.MemberId].Any(p => p.PackageId != package.PackageId && p.CreatedAtUtc < package.CreatedAtUtc);

    private static Dictionary<Guid, List<PtPackageFact>> PaidPackagesByMember(IEnumerable<PtPackageFact> packages) =>
        packages.Where(IsBought)
            .GroupBy(p => p.MemberId)
            .ToDictionary(g => g.Key, g => g.ToList());

    private static decimal Rate(int part, int whole) =>
        whole == 0 ? 0m : Math.Round(part * 100m / whole, 1);
}
