using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Progress.IntegrationEvents;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Communication;

/// <summary>The member's app says "it reached your coach": it does.</summary>
public sealed class WhatMembersSayReachesTheirCoachTests : NoticesTest
{
    [Fact]
    public async Task A_note_after_a_session_tells_the_coach_who_wrote_and_opens_that_client()
    {
        await new SessionNoteFromMemberIntegrationEventHandler(Notifier).Handle(
            new SessionNoteFromMemberIntegrationEvent(Item, Coach, Member, Gym) { Note = "ركبتي وجعتني" }, CancellationToken.None);

        var notice = Received.Should().ContainSingle().Which;
        notice.UserId.Should().Be(Coach);
        notice.Title.Should().Contain("Ahmed Ali");
        notice.Data["route"].Should().Be($"/clients/{Member}");
        notice.Data["note"].Should().Be("ركبتي وجعتني");
    }

    [Fact]
    public async Task A_goal_or_date_the_member_changed_tells_the_coach_and_opens_that_client()
    {
        await new MemberChangedGoalIntegrationEventHandler(Notifier).Handle(
            new MemberChangedGoalIntegrationEvent(Gym, Member, Coach), CancellationToken.None);

        var notice = Received.Should().ContainSingle().Which;
        (notice.UserId, notice.Data["route"]).Should().Be((Coach, $"/clients/{Member}"));
        notice.Title.Should().Be("هدف Ahmed Ali اتغيّر");
    }
}
