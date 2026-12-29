using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.IntegrationEvents;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Gyms;

/// <summary>When someone who deleted the account leaves the gym's list: only once nothing is open between them.</summary>
public sealed class DeletedAccountLeavesTheGymTests
{
    private readonly Guid _mona = Guid.NewGuid();
    private readonly IGymRepository _gyms = Substitute.For<IGymRepository>();
    private readonly IOpenAccountLookup _accounts = Substitute.For<IOpenAccountLookup>();
    private readonly IUserProfileLookup _people = Substitute.For<IUserProfileLookup>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly Gym _gym;

    public DeletedAccountLeavesTheGymTests()
    {
        _gym = _gyms.HasOpenGym();
        _gym.AddMember(new MemberId(_mona));
    }

    private bool IsOnTheList => _gym.MemberIds.Contains(new MemberId(_mona));

    private void SomethingIsOpen(bool open) =>
        _accounts.HasSomethingOpenAsync(_gym.Id, _mona, Arg.Any<CancellationToken>()).Returns(open);

    private void TheirAccountIs(string status) =>
        _people.GetProfileAsync(_mona, Arg.Any<CancellationToken>())
            .Returns(new UserProfileInfo { Id = _mona, Email = "mona@test.local", FirstName = "Mona", LastName = "Adel", Role = "trainee", Status = status });

    private LastPackageOfDeletedAccountHandler AfterAChange =>
        new(new DeletedAccountOnTheRoster(_gyms, _accounts), _people, _unitOfWork);

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task The_gym_is_told_and_keeps_them_only_while_something_is_open(bool open)
    {
        SomethingIsOpen(open);

        await new LetGoOfDeletedAccountHandler(new DeletedAccountOnTheRoster(_gyms, _accounts), _unitOfWork, _events)
            .Handle(new AccountDeletionRequestedIntegrationEvent(_mona, DateTime.UtcNow, new[] { _gym.Id }), default);

        IsOnTheList.Should().Be(open);
        _events.Received(1).Enqueue(new MemberDeletedAccountIntegrationEvent(_gym.Id, _mona) { StaysOnTheList = open });
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("deleted", false, false, "nothing is open any more")]
    [InlineData("deleted", true, true, "another package runs")]
    [InlineData("active", false, true, "a member between two packages is still a member")]
    public async Task After_a_package_closes_only_a_deleted_account_with_nothing_open_leaves(
        string account, bool open, bool stays, string because)
    {
        TheirAccountIs(account);
        SomethingIsOpen(open);

        await AfterAChange.Handle(new PackageClosedIntegrationEvent(Guid.NewGuid(), _gym.Id, _mona), default);

        IsOnTheList.Should().Be(stays, because);
    }

    [Fact]
    public async Task The_last_money_owed_comes_in_and_they_leave()
    {
        TheirAccountIs("deleted");

        await AfterAChange.Handle(new PaymentReceivedIntegrationEvent(Guid.NewGuid(), _gym.Id, _mona, 150m), default);

        IsOnTheList.Should().BeFalse();
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
