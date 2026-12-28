using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Nutrition.IntegrationEvents;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Tests.Application.Communication;

/// <summary>The member hears of a diet their coach gave or changed, and of their story; the desk hears of a story to look at.</summary>
public sealed class DietAndStoryNoticesTests : NoticesTest
{
    private Task GiveDiet(int calories, bool isEdit = false) => new MealPlanIntegrationEventHandler(Flags, Notifier)
        .Handle(new MealPlanAssignedIntegrationEvent(Item, Gym, Coach, Member, "تنشيف", calories, isEdit), default);

    private Task SubmitStory() => new SuccessStorySubmittedIntegrationEventHandler(Flags, DeskList, Notifier)
        .Handle(new SuccessStorySubmittedIntegrationEvent(Item, Gym, Member), default);

    private Task ApproveStory() => new SuccessStoryApprovedIntegrationEventHandler(Flags, Notifier)
        .Handle(new SuccessStoryApprovedIntegrationEvent(Item, Gym, Member), default);

    [Fact]
    public async Task A_new_diet_says_its_calories_unless_the_coach_set_none_and_a_changed_one_says_it_changed()
    {
        await GiveDiet(1800);
        await GiveDiet(0);
        await GiveDiet(1800, isEdit: true);

        Received.Should().OnlyContain(n => n.UserId == Member && n.Data["route"] == "/more/nutrition/meal-plan");
        Received.Select(n => n.Body).Should().Equal(
            "جهّز لك الكابتن Bassem خطة \"تنشيف\" (1800 سعرة في اليوم). افتح التطبيق وشوف أكل النهارده.",
            "جهّز لك الكابتن Bassem خطة \"تنشيف\". افتح التطبيق وشوف أكل النهارده.",
            "الكابتن Bassem عدّل خطة أكلك. افتح التطبيق وشوف أكل النهارده.");
    }

    [Fact]
    public async Task A_story_to_look_at_goes_to_theDeskList_and_an_approved_one_to_its_member()
    {
        await SubmitStory();
        await ApproveStory();

        Received.Select(n => (n.UserId, n.Data["type"], n.Data["storyId"], n.Data["gymId"])).Should().Equal(
            (Desk, "success_story_review", Item.ToString(), Gym.ToString()),
            (Member, "success_story_approved", Item.ToString(), Gym.ToString()));
        Received[0].Body.Should().StartWith("Ahmed Ali");
        Received[0].Data.Should().NotContainKey("route", "the desk's app has no page of the member's");
        Received[1].Data["route"].Should().Be("/progress/share-story");
    }

    [Fact]
    public async Task With_nobody_at_theDeskList_or_the_feature_off_nothing_is_sent()
    {
        DeskList.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(Array.Empty<Guid>());
        await SubmitStory();
        DeskList.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        Flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(false);
        await SubmitStory();
        await ApproveStory();
        await GiveDiet(1800);

        Received.Should().BeEmpty();
    }
}
