using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using static GymApp.Tests.Application.Billing.BillingSamples;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// GET /api/v1/billing/packages for a coach: the trainer filter is forced to the coach, and it
/// must hold when a member is named too. It used to be dropped then, so a coach could read a
/// member's packages with other coaches.
/// </summary>
public class CoachSeesOnlyOwnPackagesTests
{
    private static SessionPackage PackageWith(Guid coachId) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = coachId,
            MemberId = Member,
            TemplateId = Guid.NewGuid(),
            Name = "10 Sessions",
            TotalSessions = 10,
            PricePerSession = Money.Create(500m),
            TotalPrice = Money.Create(5000m),
            AssignedBy = Guid.NewGuid()
        });

    [Fact]
    public async Task A_members_packages_with_other_coaches_stay_hidden()
    {
        var coachId = Guid.NewGuid();
        var packages = Substitute.For<ISessionPackageRepository>();
        packages.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>())
            .Returns(new List<SessionPackage> { PackageWith(coachId), PackageWith(Guid.NewGuid()) });

        var result = await new GetSessionPackagesQueryHandler(packages, NoNames(), Substitute.For<IGymMembershipChecker>(), new PackageMoneyLookup(Substitute.For<IPaymentRepository>())).Handle(
            new GetSessionPackagesQuery(Gym, TrainerId: coachId, MemberId: Member, Status: null),
            CancellationToken.None);

        result.Value.Should().ContainSingle().Which.TrainerId.Should().Be(coachId);
    }
}
