using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.PackageInterests;
using GymApp.Modules.Billing.Application.Queries.PackageInterests;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Identity.Shared;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>pt.package_interest at the desk: who to call first, with their name and phone, and closing a lead.</summary>
public class PackageInterestDeskListTests
{
    private static readonly DateTime Now = new(2026, 12, 20, 10, 0, 0, DateTimeKind.Utc);

    private readonly IPackageInterestRepository _interests = Substitute.For<IPackageInterestRepository>();
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly IUserProfileLookup _profiles = Substitute.For<IUserProfileLookup>();
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();

    public PackageInterestDeskListTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _packages.GetByGymAsync(Gym, Arg.Any<CancellationToken>()).Returns(Array.Empty<SessionPackage>());
        _profiles.GetProfilesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserProfileInfo>
        {
            [Member] = new()
            {
                Id = Member, Email = "a@x.com", FirstName = "Ahmed", LastName = "Ali", PhoneNumber = "+201000000123", Role = "Trainee", Status = "Active",
            },
        });
    }

    private static PackageInterest Lead(int daysAgo) => PackageInterest.ForPackage(PaidPackage(8), Now.AddDays(-daysAgo));

    private async Task<IReadOnlyList<PackageInterestDto>> DeskListAsync(params PackageInterest[] leads)
    {
        _interests.GetByGymAsync(Gym, Arg.Any<CancellationToken>()).Returns(leads);
        var result = await new GetPackageInterestsQueryHandler(_interests, _packages, _profiles, _flags)
            .Handle(new GetPackageInterestsQuery(Gym, PackageInterestStates.All), CancellationToken.None);
        return result.Value;
    }

    [Fact]
    public async Task Whoever_has_waited_longest_is_called_first_and_a_closed_lead_drops_to_the_end()
    {
        var closed = Lead(daysAgo: 9);
        closed.Dismiss(Guid.NewGuid(), Now);
        var (recent, waiting) = (Lead(daysAgo: 1), Lead(daysAgo: 4));

        var rows = await DeskListAsync(closed, recent, waiting);

        rows.Select(r => (r.Id, r.State)).Should().Equal(
            (waiting.Id, "pending"), (recent.Id, "pending"), (closed.Id, "dismissed"));
    }

    [Fact]
    public async Task The_desk_sees_who_to_call_and_on_which_number()
    {
        var row = (await DeskListAsync(Lead(daysAgo: 1))).Single();

        (row.MemberName, row.MemberPhone).Should().Be(("Ahmed Ali", "+201000000123"));
        row.TrainerName.Should().BeEmpty("the coach's profile is not known here");
    }

    private Task<GymApp.Common.Domain.Result> CloseAsync(PackageInterest lead, Guid gymId)
    {
        _flags.IsEnabledAsync(gymId, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _interests.GetByIdAsync(lead.Id, Arg.Any<CancellationToken>()).Returns(lead);
        var clock = Substitute.For<IDateTimeProvider>();
        clock.UtcNow.Returns(Now);
        return new DismissPackageInterestCommandHandler(_interests, _flags, clock, _unitOfWork)
            .Handle(new DismissPackageInterestCommand(gymId, lead.Id, Coach), CancellationToken.None);
    }

    [Fact]
    public async Task Closing_a_lead_is_saved_with_who_closed_it()
    {
        var lead = Lead(daysAgo: 1);

        (await CloseAsync(lead, Gym)).IsSuccess.Should().BeTrue();

        (lead.Status, lead.DismissedBy, lead.DismissedAt).Should().Be((PackageInterestStatus.Dismissed, Coach, Now));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Another_gym_cannot_close_the_lead()
    {
        var lead = Lead(daysAgo: 1);

        (await CloseAsync(lead, Guid.NewGuid())).Error.Should().Be(BillingErrors.PackageInterestNotFound);

        lead.Status.Should().Be(PackageInterestStatus.Open);
    }
}
