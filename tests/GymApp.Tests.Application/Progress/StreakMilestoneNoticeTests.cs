using GymApp.Common.Application.Messaging;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.DomainEventHandlers;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Tests.Application.Progress;

/// <summary>A member who comes 7 days in a row is congratulated; the milestone used to stop inside Progress.</summary>
public sealed class StreakMilestoneNoticeTests
{
    [Fact]
    public async Task A_milestone_is_passed_on_to_be_told_to_the_member()
    {
        Guid member = Guid.NewGuid(), gym = Guid.NewGuid();
        var events = Substitute.For<IIntegrationEventPublisher>();
        var unitOfWork = Substitute.For<IProgressUnitOfWork>();

        await new StreakMilestoneReachedDomainEventHandler(events, unitOfWork)
            .Handle(new StreakMilestoneReachedDomainEvent(member, gym, "DailyCheckIn", 7), default);

        events.Received(1).Enqueue(new StreakMilestoneReachedIntegrationEvent(member, gym, "DailyCheckIn", 7));
        await unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
