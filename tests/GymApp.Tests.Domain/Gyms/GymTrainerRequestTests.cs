using FluentAssertions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Events;

namespace GymApp.Tests.Domain.Gyms;

public sealed class GymTrainerRequestTests
{
    private static GymTrainerRequest Rejected()
    {
        var request = GymTrainerRequest.CreatePending(Guid.NewGuid(), Guid.NewGuid());
        request.Reject();
        request.ClearDomainEvents();
        return request;
    }

    [Fact]
    public void Approve_OnRejectedRequest_StaysRejected()
    {
        var request = Rejected();

        var result = request.Approve();

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("Gyms.TrainerAlreadyRejected");
        request.Status.Should().Be(TrainerRequestStatus.Rejected);
    }

    // Staff adding a removed coach back: the old Rejected request must end up Approved.
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void ApproveDirectly_FromPendingOrRejected_ApprovesAndRaisesEvent(bool startRejected)
    {
        var request = startRejected
            ? Rejected()
            : GymTrainerRequest.CreatePending(Guid.NewGuid(), Guid.NewGuid());

        request.ApproveDirectly();

        request.Status.Should().Be(TrainerRequestStatus.Approved);
        request.DecidedAt.Should().NotBeNull();
        request.GetDomainEvents().Should().ContainSingle().Which.Should().BeOfType<TrainerApprovedDomainEvent>();
    }

    [Fact]
    public void ApproveDirectly_OnApprovedRequest_DoesNothing()
    {
        var request = GymTrainerRequest.CreateApproved(Guid.NewGuid(), Guid.NewGuid());
        var decidedAt = request.DecidedAt;

        request.ApproveDirectly();

        request.DecidedAt.Should().Be(decidedAt);
        request.GetDomainEvents().Should().BeEmpty();
    }

    // The coach's page in the app: a new list replaces the old one, an emptied bio is removed, and
    // what the form left out stays.
    [Fact]
    public void Editing_a_coachs_profile_replaces_what_was_sent_and_keeps_the_rest()
    {
        var coach = GymTrainerRequest.CreateApproved(Guid.NewGuid(), Guid.NewGuid());
        coach.UpdateProfile(new[] { "Boxing", " boxing ", "Yoga" }, " Ten years ");
        coach.Specializations.Should().Equal("Boxing", "Yoga");

        coach.UpdateProfile(new[] { "HIIT" }, bio: null);
        (string.Join(",", coach.Specializations), coach.Bio).Should().Be(("HIIT", "Ten years"));

        coach.UpdateProfile(specializations: null, bio: "  ");
        (string.Join(",", coach.Specializations), coach.Bio).Should().Be(("HIIT", null));
    }

    [Fact]
    public void Removing_a_coach_is_announced_once()
    {
        var request = GymTrainerRequest.CreateApproved(Guid.NewGuid(), Guid.NewGuid());

        request.Reject();
        request.Reject();

        request.Status.Should().Be(TrainerRequestStatus.Rejected);
        request.GetDomainEvents().Should().ContainSingle().Which.Should().BeOfType<TrainerRejectedDomainEvent>();
    }
}
