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
    public async Task A_story_to_look_at_goes_to_the_owner_who_has_the_page_and_an_approved_one_to_its_member()
    {
        await SubmitStory();
        await ApproveStory();

        Received.Select(n => (n.UserId, n.Data["type"], n.Data["storyId"], n.Data["gymId"])).Should().Equal(
            (Owner, "success_story_review", Item.ToString(), Gym.ToString()),
            (Member, "success_story_approved", Item.ToString(), Gym.ToString()));
        Received[0].Body.Should().StartWith("Ahmed Ali");
        Received[0].Data.Should().NotContainKey("route", "the desk's app has no page of the member's");
        Received[1].Data["route"].Should().Be("/progress/share-story");
    }

    // Refused in silence: they went on waiting for it to show.
    [Fact]
    public async Task A_story_the_gym_will_not_show_is_told_to_its_member_and_opens_it()
    {
        await new SuccessStoryApprovedIntegrationEventHandler(Flags, Notifier)
            .Handle(new SuccessStoryRejectedIntegrationEvent(Item, Gym, Member), default);

        var notice = Received.Should().ContainSingle().Which;
        (notice.UserId, notice.Data["route"]).Should().Be((Member, "/progress/share-story"));
        notice.Body.Should().Contain("صورك لسه ليك لوحدك");
    }

    [Fact]
    public async Task What_the_gym_wrote_with_its_no_reaches_the_member_and_so_does_a_story_taken_down()
    {
        var handler = new SuccessStoryApprovedIntegrationEventHandler(Flags, Notifier);
        await handler.Handle(new SuccessStoryRejectedIntegrationEvent(Item, Gym, Member, " الصورة مش واضحة "), default);
        await handler.Handle(new SuccessStoryTakenDownIntegrationEvent(Item, Gym, Member), default);

        Received.Select(n => n.UserId).Should().Equal(Member, Member);
        Received[0].Body.Should().Contain("كتبوا لك: «الصورة مش واضحة».");
        Received[1].Title.Should().Be("قصتك مابقتش ظاهرة للأعضاء");
        Received[1].Body.Should().NotContain("كتبوا لك");
    }

    [Fact]
    public async Task With_nobody_at_theDeskList_or_the_feature_off_nothing_is_sent()
    {
        DeskList.GetDecidersAsync(Gym, Arg.Any<CancellationToken>()).Returns(Array.Empty<Guid>());
        await SubmitStory();
        DeskList.GetDecidersAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Owner });
        Flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(false);
        await SubmitStory();
        await ApproveStory();
        await GiveDiet(1800);

        Received.Should().BeEmpty();
    }
}
