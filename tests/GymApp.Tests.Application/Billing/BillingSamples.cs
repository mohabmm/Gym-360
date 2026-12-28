using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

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

    /// <summary>The names the gym's lists look up by user id; anyone else is unknown.</summary>
    public static IUserDisplayLookup Names(params (Guid UserId, string FullName)[] people)
    {
        var lookup = Substitute.For<IUserDisplayLookup>();
        lookup.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(call => people
            .Where(p => call.Arg<IEnumerable<Guid>>().Contains(p.UserId))
            .ToDictionary(p => p.UserId, p => new UserDisplay(p.UserId, p.FullName, PhotoUrl: null)));
        return lookup;
    }

    /// <summary>The desk's view of packages nobody recorded money for.</summary>
    public static DeskPackageView DeskView() =>
        new(new PackageMoneyLookup(Substitute.For<IPaymentRepository>()), Substitute.For<IRemovedTrainerLookup>(), NoNames());

    public static IUserDisplayLookup NoNames() => Names();

    public static SessionPackage UsedUp(this SessionPackage package)
    {
        while (package.RemainingSessions > 0)
            package.UseSession(Guid.NewGuid());
        return package;
    }
}
