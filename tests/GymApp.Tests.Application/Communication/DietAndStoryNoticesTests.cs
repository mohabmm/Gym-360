using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Nutrition.IntegrationEvents;
using GymApp.Modules.Progress.IntegrationEvents;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Communication;

/// <summary>The member hears of a diet their coach gave or changed, and of their story; the desk hears of a story to look at.</summary>
public sealed class DietAndStoryNoticesTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Desk = Guid.NewGuid();
    private static readonly Guid Item = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IGymDeskLookup _desk = Substitute.For<IGymDeskLookup>();
    private readonly PtNotifier _notifier;
    private readonly List<Notification> _received = new();

    public DietAndStoryNoticesTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        var inbox = Substitute.For<INotificationRepository>();
        inbox.AddAsync(Arg.Do<Notification>(_received.Add), Arg.Any<CancellationToken>());
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>
        {
            [Member] = new(Member, "Ahmed Ali", null),
            [Coach] = new(Coach, "Bassem", null),
        });
        var push = new PtPushSender(Substitute.For<IPushNotificationService>(), NullLogger<PtPushSender>.Instance);
        _notifier = new PtNotifier(inbox, Substitute.For<INotificationPreferenceRepository>(), push, users, Substitute.For<ICommunicationUnitOfWork>());
    }

    private Task GiveDiet(int calories, bool isEdit = false) => new MealPlanIntegrationEventHandler(_flags, _notifier)
        .Handle(new MealPlanAssignedIntegrationEvent(Item, Gym, Coach, Member, "تنشيف", calories, isEdit), default);

    private Task SubmitStory() => new SuccessStorySubmittedIntegrationEventHandler(_flags, _desk, _notifier)
        .Handle(new SuccessStorySubmittedIntegrationEvent(Item, Gym, Member), default);

    private Task ApproveStory() => new SuccessStoryApprovedIntegrationEventHandler(_flags, _notifier)
        .Handle(new SuccessStoryApprovedIntegrationEvent(Item, Gym, Member), default);

    [Fact]
    public async Task A_new_diet_says_its_calories_unless_the_coach_set_none_and_a_changed_one_says_it_changed()
    {
        await GiveDiet(1800);
        await GiveDiet(0);
        await GiveDiet(1800, isEdit: true);

        _received.Should().OnlyContain(n => n.UserId == Member && n.Data["route"] == "/more/nutrition/meal-plan");
        _received.Select(n => n.Body).Should().Equal(
            "جهّز لك الكابتن Bassem خطة \"تنشيف\" (1800 سعرة في اليوم). افتح التطبيق وشوف أكل النهارده.",
            "جهّز لك الكابتن Bassem خطة \"تنشيف\". افتح التطبيق وشوف أكل النهارده.",
            "الكابتن Bassem عدّل خطة أكلك. افتح التطبيق وشوف أكل النهارده.");
    }

    [Fact]
    public async Task A_story_to_look_at_goes_to_the_desk_and_an_approved_one_to_its_member()
    {
        await SubmitStory();
        await ApproveStory();

        _received.Select(n => (n.UserId, n.Data["type"], n.Data["storyId"], n.Data["gymId"])).Should().Equal(
            (Desk, "success_story_review", Item.ToString(), Gym.ToString()),
            (Member, "success_story_approved", Item.ToString(), Gym.ToString()));
        _received[0].Body.Should().StartWith("Ahmed Ali");
        _received[0].Data.Should().NotContainKey("route", "the desk's app has no page of the member's");
        _received[1].Data["route"].Should().Be("/progress/share-story");
    }

    [Fact]
    public async Task With_nobody_at_the_desk_or_the_feature_off_nothing_is_sent()
    {
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(Array.Empty<Guid>());
        await SubmitStory();
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(false);
        await SubmitStory();
        await ApproveStory();
        await GiveDiet(1800);

        _received.Should().BeEmpty();
    }
}
