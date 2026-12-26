using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>One gym, one member and one coach with real numbers, for the billing handler tests.</summary>
internal static class BillingSamples
{
    public static readonly Guid Gym = Guid.NewGuid();
    public static readonly Guid Coach = Guid.NewGuid();
    public static readonly Guid Member = Guid.NewGuid();

    /// <summary>A package the member bought from the coach at 200 EGP a session.</summary>
    public static SessionPackage PaidPackage(int sessions, Guid? coachId = null) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = coachId ?? Coach,
            MemberId = Member,
            TemplateId = Guid.Empty,
            Name = $"Custom: {sessions} sessions",
            TotalSessions = sessions,
            PricePerSession = Money.Create(200m),
            TotalPrice = Money.Create(200m * sessions),
            AssignedBy = Guid.NewGuid(),
        });

    public static SessionPackage UsedUp(this SessionPackage package)
    {
        while (package.RemainingSessions > 0)
            package.UseSession(Guid.NewGuid());
        return package;
    }
}
