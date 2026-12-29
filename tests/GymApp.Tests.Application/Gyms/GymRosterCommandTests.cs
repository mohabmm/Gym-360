using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.AddMember;
using GymApp.Modules.Gyms.Application.Commands.AddStaff;
using GymApp.Modules.Gyms.Application.Commands.AddTrainer;
using GymApp.Modules.Gyms.Application.Commands.ApproveTrainer;
using GymApp.Modules.Gyms.Application.Commands.FreezeMember;
using GymApp.Modules.Gyms.Application.Commands.RejectTrainer;
using GymApp.Modules.Gyms.Application.Commands.RemoveMember;
using GymApp.Modules.Gyms.Application.Commands.SetTrainerRate;
using GymApp.Modules.Gyms.Application.Commands.UnfreezeMember;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Application.IntegrationEvents;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// Who is in the gym: members, coaches and staff are added up to the number the gym's plan pays
/// for, frozen, removed, and coaches are given their rate per session.
/// </summary>
public class GymRosterCommandTests
{
    private readonly IGymRepository _gyms = Substitute.For<IGymRepository>();
    private readonly IGymMemberRepository _members = Substitute.For<IGymMemberRepository>();
    private readonly IGymTrainerRequestRepository _requests = Substitute.For<IGymTrainerRequestRepository>();
    private readonly IStaffRoleRepository _staff = Substitute.For<IStaffRoleRepository>();
    private readonly ITrainerRateRepository _rates = Substitute.For<ITrainerRateRepository>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();
    private readonly IGymQueryService _counts = Substitute.For<IGymQueryService>();
    private readonly IGymMemberDirectory _directory = Substitute.For<IGymMemberDirectory>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly Gym _gym;
    private readonly Guid _person = Guid.NewGuid();

    public GymRosterCommandTests() => _gym = _gyms.HasOpenGym();

    private Task ShouldBeSavedAsync(int times = 1) =>
        _unitOfWork.Received(times).SaveChangesAsync(Arg.Any<CancellationToken>());

    public enum Newcomer { Member, Coach, Staff }

    /// <summary>Someone who joins a gym whose plan pays for so many people, with so many already there.</summary>
    public sealed record Joining(Newcomer Who, int Allowed, int AlreadyThere, bool IsAdded);

    // The plan pays for a number of people. The last paid place can be filled, the next is
    // refused, and a plan with no limit (0) never refuses.
    public static TheoryData<Joining> PlanPlaces => new()
    {
        new Joining(Newcomer.Member, Allowed: 100, AlreadyThere: 99, IsAdded: true),
        new Joining(Newcomer.Member, Allowed: 100, AlreadyThere: 100, IsAdded: false),
        new Joining(Newcomer.Member, Allowed: 0, AlreadyThere: 5000, IsAdded: true),
        new Joining(Newcomer.Coach, Allowed: 10, AlreadyThere: 9, IsAdded: true),
        new Joining(Newcomer.Coach, Allowed: 10, AlreadyThere: 10, IsAdded: false),
        new Joining(Newcomer.Coach, Allowed: 0, AlreadyThere: 70, IsAdded: true),
        new Joining(Newcomer.Staff, Allowed: 3, AlreadyThere: 2, IsAdded: true),
        new Joining(Newcomer.Staff, Allowed: 3, AlreadyThere: 3, IsAdded: false),
        new Joining(Newcomer.Staff, Allowed: 0, AlreadyThere: 40, IsAdded: true),
    };

    private void PlanAllows(Joining joining)
    {
        _plan.GetMemberLimitAsync(default, default).ReturnsForAnyArgs(joining.Allowed);
        _plan.GetTrainerLimitAsync(default, default).ReturnsForAnyArgs(joining.Allowed);
        _plan.GetStaffLimitAsync(default, default).ReturnsForAnyArgs(joining.Allowed);
        _counts.GetMemberCountAsync(default!, default).ReturnsForAnyArgs(joining.AlreadyThere);
        _counts.GetTrainerCountAsync(default!, default).ReturnsForAnyArgs(joining.AlreadyThere);
        _counts.GetStaffCountAsync(default!, default).ReturnsForAnyArgs(joining.AlreadyThere);
    }

    private Task<Result> AddStaffAsync(string role) =>
        new AddStaffCommandHandler(_gyms, _staff, new GymSeatLimitChecker(_plan, _counts), _unitOfWork, _events)
            .Handle(new AddStaffCommand(_gym.Id, _person, role), CancellationToken.None);

    private Task<Result> AddAsync(Newcomer who)
    {
        var seats = new GymSeatLimitChecker(_plan, _counts);
        return who switch
        {
            Newcomer.Member => new AddMemberCommandHandler(_gyms, seats, _directory, _unitOfWork, _events)
                .Handle(new AddMemberCommand(_gym.Id, _person, "Mixed", null), CancellationToken.None),
            Newcomer.Coach => new AddTrainerCommandHandler(_gyms, seats, _requests, _unitOfWork, _events)
                .Handle(new AddTrainerCommand(_gym.Id, _person), CancellationToken.None),
            _ => AddStaffAsync("Receptionist"),
        };
    }

    [Theory]
    [MemberData(nameof(PlanPlaces))]
    public async Task Someone_is_added_only_while_the_plan_has_a_place(Joining joining)
    {
        PlanAllows(joining);

        var result = await AddAsync(joining.Who);

        result.IsSuccess.Should().Be(joining.IsAdded);
        await ShouldBeSavedAsync(joining.IsAdded ? 1 : 0);
    }

    [Fact]
    public async Task A_new_member_is_told_to_the_account_side_with_their_member_number()
    {
        _directory.RegisterAsync(new GymMemberRegistration(_gym.Id, _person) { Section = "Mixed", IsJoiningNow = true }, Arg.Any<CancellationToken>()).Returns("100245");

        await AddAsync(Newcomer.Member);

        _gym.MemberIds.Should().Contain(new MemberId(_person));
        _events.Received(1).Enqueue(new MemberAddedToGymIntegrationEvent(_gym.Id, _person, "Mixed", "100245"));
    }

    [Fact]
    public async Task Staff_get_the_role_they_are_added_with()
    {
        (await AddStaffAsync("receptionist")).Outcome().Should().Be("ok");

        _events.Received(1).Enqueue(new StaffAddedToGymIntegrationEvent(_gym.Id, _person, "Receptionist"));
        await _staff.Received(1).AddAsync(
            Arg.Is<StaffRole>(r => r.UserId == _person && r.Role == StaffRoleType.Receptionist), Arg.Any<CancellationToken>());
    }

    // "99" is no job: it used to be saved as a role nobody has.
    [Theory]
    [InlineData("Janitor")]
    [InlineData("99")]
    public async Task A_role_the_gym_does_not_know_adds_nobody(string role)
    {
        (await AddStaffAsync(role)).Outcome().Should().Be("Gyms.InvalidRole");

        _events.ReceivedCalls().Should().BeEmpty();
        await _staff.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task Someone_who_already_works_here_is_not_added_twice()
    {
        _staff.GetByUserAndGymAsync(_person, _gym.Id, Arg.Any<CancellationToken>())
            .Returns(StaffRole.Create(_gym.Id, _person, StaffRoleType.Manager));

        (await AddStaffAsync("Receptionist")).Outcome().Should().Be("Gyms.StaffAlreadyExists");
    }

    [Fact]
    public async Task Freezing_and_unfreezing_a_member_is_saved_and_not_done_twice()
    {
        var member = GymMember.Create(_gym.Id, _person, "M-1", null);
        _members.GetAsync(_gym.Id, _person, Arg.Any<CancellationToken>()).Returns(member);
        Task<Result> Freeze() => new FreezeMemberCommandHandler(_members, _unitOfWork).Handle(new(_gym.Id, _person), default);
        Task<Result> Unfreeze() => new UnfreezeMemberCommandHandler(_members, _unitOfWork).Handle(new(_gym.Id, _person), default);

        (await Freeze()).IsSuccess.Should().BeTrue();
        (member.IsFrozen, member.FrozenAt.HasValue).Should().Be((true, true));
        (await Freeze()).IsFailure.Should().BeTrue();
        (await Unfreeze()).IsSuccess.Should().BeTrue();
        (member.IsFrozen, member.FrozenAt.HasValue).Should().Be((false, false));

        await ShouldBeSavedAsync(times: 2);
    }

    [Fact]
    public async Task Removing_a_member_takes_them_off_the_roster()
    {
        _gym.AddMember(new MemberId(_person));

        var result = await new RemoveMemberCommandHandler(_gyms, _unitOfWork, _events).Handle(new(_gym.Id, _person), default);

        result.IsSuccess.Should().BeTrue();
        _gym.MemberIds.Should().BeEmpty();
        await ShouldBeSavedAsync();
    }

    private GymTrainerRequest JoinRequest()
    {
        var request = GymTrainerRequest.CreatePending(_gym.Id, _person);
        _requests.GetAsync(_gym.Id, _person, Arg.Any<CancellationToken>()).Returns(request);
        return request;
    }

    private Task<Result> ApproveAsync() =>
        new ApproveTrainerCommandHandler(_gyms, _requests, _unitOfWork).Handle(new(_gym.Id, _person), default);

    private Task<Result> RejectAsync() =>
        new RejectTrainerCommandHandler(_gyms, new TrainerExit(
            _gyms, _requests, _unitOfWork, new CoachFarewell(_events, Substitute.For<ICoachClients>(), Substitute.For<IGymJobs>()))).Handle(new(_gym.Id, _person), default);

    [Fact]
    public async Task Approving_a_coach_puts_them_on_the_roster_and_removing_them_takes_them_off()
    {
        var request = JoinRequest();

        (await ApproveAsync()).IsSuccess.Should().BeTrue();
        (request.Status, _gym.TrainerIds.Count).Should().Be((TrainerRequestStatus.Approved, 1));

        (await RejectAsync()).IsSuccess.Should().BeTrue();
        (request.Status, _gym.TrainerIds.Count).Should().Be((TrainerRequestStatus.Rejected, 0));
        await ShouldBeSavedAsync(times: 2);
    }

    // The coach typed the gym's code, so they are on the roster before anyone presses approve.
    [Fact]
    public async Task Approving_a_coach_who_is_already_on_the_roster_works_and_does_not_double_them()
    {
        _gym.AddTrainer(new TrainerId(_person));

        (await ApproveAsync()).IsSuccess.Should().BeTrue();

        _gym.TrainerIds.Should().ContainSingle();
        await _requests.Received(1).AddAsync(
            Arg.Is<GymTrainerRequest>(r => r.TrainerId == _person && r.Status == TrainerRequestStatus.Approved), Arg.Any<CancellationToken>());
    }

    // A coach the gym removed cannot be slipped back in from an old "approve" button.
    [Fact]
    public async Task A_removed_coach_is_not_approved_again()
    {
        JoinRequest().Reject();

        (await ApproveAsync()).Outcome().Should().Be("Gyms.TrainerAlreadyRejected");

        _gym.TrainerIds.Should().BeEmpty();
        await ShouldBeSavedAsync(times: 0);
    }

    // A coach added before join requests existed has none; removing them must still stick.
    [Fact]
    public async Task Removing_a_coach_with_no_join_request_records_that_they_were_removed()
    {
        _gym.AddTrainer(new TrainerId(_person));

        await RejectAsync();

        _gym.TrainerIds.Should().BeEmpty();
        await _requests.Received(1).AddAsync(
            Arg.Is<GymTrainerRequest>(r => r.TrainerId == _person && r.Status == TrainerRequestStatus.Rejected),
            Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Somebody_who_is_no_coach_here_cannot_be_removed_as_one()
    {
        (await RejectAsync()).Outcome().Should().Be("Gyms.TrainerNotFound");
        await ShouldBeSavedAsync(times: 0);
    }

    private Task SetRateAsync(decimal rate) =>
        new SetTrainerRateCommandHandler(_gyms, _rates, _unitOfWork)
            .Handle(new SetTrainerRateCommand(_gym.Id, _person, rate, Guid.NewGuid()), CancellationToken.None);

    [Fact]
    public async Task A_coachs_rate_is_saved_the_first_time_and_replaced_after_that()
    {
        TrainerRate? saved = null;
        await _rates.AddAsync(Arg.Do<TrainerRate>(r => saved = r), Arg.Any<CancellationToken>());

        await SetRateAsync(150m);
        (saved!.TrainerId, saved.RatePerSession).Should().Be((_person, 150m));

        _rates.GetByTrainerAsync(_gym.Id, _person, Arg.Any<CancellationToken>()).Returns(saved);
        await SetRateAsync(180m);

        saved.RatePerSession.Should().Be(180m);
        await _rates.ReceivedWithAnyArgs(1).AddAsync(default!, default);
        await ShouldBeSavedAsync(times: 2);
    }

    // The coach could go on recording sessions for someone whose account was gone.
    [Fact]
    public async Task Someone_who_deletes_the_account_leaves_the_gyms_list_and_the_gym_is_told()
    {
        _gym.AddMember(new MemberId(_person));
        var handler = new LetGoOfDeletedAccountHandler(
            new DeletedAccountOnTheRoster(_gyms, Substitute.For<IOpenAccountLookup>()), _unitOfWork, _events);

        await handler.Handle(new AccountDeletionRequestedIntegrationEvent(_person, DateTime.UtcNow, new[] { _gym.Id }), default);

        _gym.MemberIds.Should().NotContain(new MemberId(_person));
        _events.Received(1).Enqueue(new MemberDeletedAccountIntegrationEvent(_gym.Id, _person));
        await ShouldBeSavedAsync();
    }
}
