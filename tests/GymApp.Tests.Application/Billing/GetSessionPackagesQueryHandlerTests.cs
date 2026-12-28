using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// GET /api/v1/billing/packages — the staff "Active Packages" list calls it with
/// only the gym, and must get every package in that gym back.
/// </summary>
public class GetSessionPackagesQueryHandlerTests
{
    private readonly ISessionPackageRepository _packageRepository = Substitute.For<ISessionPackageRepository>();
    private readonly GetSessionPackagesQueryHandler _handler;
    private readonly Guid _gymId = Guid.NewGuid();
    private readonly Guid _mona = Guid.NewGuid();
    private readonly Guid _karim = Guid.NewGuid();
    private readonly IGymMembershipChecker _gym = Substitute.For<IGymMembershipChecker>();
    private readonly List<Guid> _roster = [];

    public GetSessionPackagesQueryHandlerTests()
    {
        _handler = new GetSessionPackagesQueryHandler(_packageRepository, BillingSamples.Names((_mona, "Mona Adel"), (_karim, "Karim Adel")), _gym, new PackageMoneyLookup(Substitute.For<IPaymentRepository>()));
        _gym.GetMemberIdsAsync(_gymId, Arg.Any<CancellationToken>()).Returns(_roster);
    }

    /// <summary>A package of a member who is in the gym.</summary>
    private SessionPackage Package(Guid? trainerId = null, Guid? memberId = null)
    {
        var member = memberId ?? Guid.NewGuid();
        _roster.Add(member);
        return Sold(trainerId ?? Guid.NewGuid(), member);
    }

    private SessionPackage Sold(Guid trainerId, Guid memberId) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = _gymId,
            TrainerId = trainerId,
            MemberId = memberId,
            TemplateId = Guid.NewGuid(),
            Name = "10 Sessions",
            TotalSessions = 10,
            PricePerSession = Money.Create(500m),
            TotalPrice = Money.Create(5000m),
            AssignedBy = Guid.NewGuid()
        });

    private void GymHas(params SessionPackage[] packages) =>
        _packageRepository.GetByGymAsync(_gymId, Arg.Any<CancellationToken>()).Returns(packages);

    private GetSessionPackagesQuery WholeGym => new(_gymId, TrainerId: null, MemberId: null, Status: null);

    private async Task<List<SessionPackageDto>> ListAsync(GetSessionPackagesQuery query)
    {
        var result = await _handler.Handle(query, CancellationToken.None);
        result.IsSuccess.Should().BeTrue();
        return result.Value;
    }

    [Fact]
    public async Task Handle_WithoutMemberOrTrainer_ReturnsEveryPackageInTheGym()
    {
        GymHas(Package(), Package());

        (await ListAsync(WholeGym)).Should().HaveCount(2);

        await _packageRepository.DidNotReceive()
            .GetByTrainerAsync(Arg.Any<Guid>(), Arg.Any<Guid>(), Arg.Any<CancellationToken>());
    }

    /// <summary>The desk's member page said "Current coach: coach".</summary>
    [Fact]
    public async Task Every_package_says_whose_it_is_and_who_coaches_it()
    {
        GymHas(Package(_karim, _mona));

        var package = (await ListAsync(WholeGym)).Single();

        (package.MemberName, package.TrainerName).Should().Be(("Mona Adel", "Karim Adel"));
    }

    [Fact]
    public async Task Someone_the_gym_removed_is_off_the_list_but_their_own_packages_still_answer()
    {
        var gone = Guid.NewGuid();
        var (here, left) = (Package(), Sold(Guid.NewGuid(), gone));
        GymHas(here, left);
        _packageRepository.GetByMemberAsync(_gymId, gone, Arg.Any<CancellationToken>()).Returns([left]);

        (await ListAsync(WholeGym)).Select(p => p.Id).Should().Equal(here.Id);
        (await ListAsync(WholeGym with { MemberId = gone })).Select(p => p.Id).Should().Equal(left.Id);
    }

    // The site's Packages tab showed "—" for every member, because the name was never sent.
    [Fact]
    public async Task Each_package_carries_its_members_name_and_none_when_the_account_is_gone()
    {
        var (monas, unknown) = (Package(memberId: _mona), Package());
        GymHas(monas, unknown);

        var listed = await ListAsync(WholeGym);

        listed.Select(p => (p.Id, p.MemberName)).Should().Equal((monas.Id, "Mona Adel"), (unknown.Id, null));
    }

    [Fact]
    public async Task Handle_WithMember_QueriesThatMemberOnly()
    {
        var memberId = Guid.NewGuid();
        _packageRepository.GetByMemberAsync(_gymId, memberId, Arg.Any<CancellationToken>())
            .Returns(new List<SessionPackage> { Package(memberId: memberId) });

        var listed = await ListAsync(WholeGym with { MemberId = memberId });

        listed.Should().ContainSingle().Which.MemberId.Should().Be(memberId);
        await _packageRepository.DidNotReceive().GetByGymAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_WithTrainer_QueriesThatTrainerOnly()
    {
        var trainerId = Guid.NewGuid();
        _packageRepository.GetByTrainerAsync(_gymId, trainerId, Arg.Any<CancellationToken>())
            .Returns(new List<SessionPackage> { Package(trainerId: trainerId) });

        (await ListAsync(WholeGym with { TrainerId = trainerId }))
            .Should().ContainSingle().Which.TrainerId.Should().Be(trainerId);
    }

    [Fact]
    public async Task Handle_GymWideWithStatus_FiltersByStatus()
    {
        GymHas(Package(), Package(), Package().UsedUp());

        (await ListAsync(WholeGym with { Status = "active" })).Should().HaveCount(2);
        (await ListAsync(WholeGym with { Status = "Exhausted" }))
            .Should().ContainSingle().Which.RemainingSessions.Should().Be(0);
    }
}
