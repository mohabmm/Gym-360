using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Communication;

/// <summary>A gym with a member (Ahmed Ali), a coach (Bassem) and someone at the desk; every feature is on and what they receive is kept.</summary>
public abstract class NoticesTest
{
    protected static readonly Guid Gym = Guid.NewGuid();
    protected static readonly Guid Member = Guid.NewGuid();
    protected static readonly Guid Coach = Guid.NewGuid();
    protected static readonly Guid Desk = Guid.NewGuid();

    /// <summary>Who decides at the gym: the owner, and a manager.</summary>
    protected static readonly Guid Owner = Guid.NewGuid();
    protected static readonly Guid Item = Guid.NewGuid();

    protected IFeatureFlagService Flags { get; } = Substitute.For<IFeatureFlagService>();

    protected IGymDeskLookup DeskList { get; } = Substitute.For<IGymDeskLookup>();

    protected IPushNotificationService Push { get; } = Substitute.For<IPushNotificationService>();

    private protected PtNotifier Notifier { get; }

    protected List<Notification> Received { get; } = new();

    protected NoticesTest()
    {
        Flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        DeskList.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        DeskList.GetDecidersAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Owner });
        var inbox = Substitute.For<INotificationRepository>();
        inbox.AddAsync(Arg.Do<Notification>(Received.Add), Arg.Any<CancellationToken>());
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>
        {
            [Member] = new(Member, "Ahmed Ali", null),
            [Coach] = new(Coach, "Bassem", null),
        });
        var push = new PtPushSender(Push, NullLogger<PtPushSender>.Instance);
        Notifier = new PtNotifier(inbox, Substitute.For<INotificationPreferenceRepository>(), push, users, Substitute.For<ICommunicationUnitOfWork>());
    }

    protected void SwitchedOff(string flag) => Flags.IsEnabledAsync(Gym, flag, Arg.Any<CancellationToken>()).Returns(false);
}
