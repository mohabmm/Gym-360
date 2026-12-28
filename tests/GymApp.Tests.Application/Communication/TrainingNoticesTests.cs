using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Gamification.IntegrationEvents;
using GymApp.Modules.Progress.IntegrationEvents;
using GymApp.Modules.Training.IntegrationEvents;

namespace GymApp.Tests.Application.Communication;

/// <summary>What the phone says about training: a new plan, days in a row, the first month's prize, and the stars a coach got.</summary>
public sealed class TrainingNoticesTests : NoticesTest
{
    private Task GivePlan(string? arabicName) => new TrainingPlanIntegrationEventHandler(Flags, Notifier)
        .Handle(new TrainingPlanAssignedIntegrationEvent(Item, Gym, Coach, Member, "Strength", arabicName), default);

    private Task Streak(int days, string kind) => new StreakMilestoneReachedIntegrationEventHandler(Flags, Notifier)
        .Handle(new StreakMilestoneReachedIntegrationEvent(Member, Gym, kind, days), default);

    private Task Rate(int stars) => new TrainerRatedIntegrationEventHandler(Flags, Notifier)
        .Handle(new TrainerRatedIntegrationEvent(Coach, Gym, stars), default);

    private Task WinTheFirstMonth(Guid? coach) => new FirstMonthChallengeReachedIntegrationEventHandler(Flags, DeskList, Notifier)
        .Handle(new FirstMonthChallengeReachedIntegrationEvent(Gym, Item, Member, coach, 12, 12, "تيشيرت", "T-shirt"), default);

    [Fact]
    public async Task A_plan_is_called_by_its_arabic_name_when_it_has_one_and_opens_on_a_tap()
    {
        await GivePlan("قوة");
        await GivePlan(null);

        Received.Should().OnlyContain(n => n.UserId == Member && n.Body.Contains("Bassem") && n.Data["route"] == "/plan");
        Received[0].Body.Should().Contain("قوة").And.NotContain("Strength");
        Received[1].Body.Should().Contain("Strength");
    }

    [Fact]
    public async Task Days_in_a_row_are_counted_in_proper_arabic_and_say_what_was_done()
    {
        await Streak(7, "DailyCheckIn");
        await Streak(30, "DailyWorkout");

        Received.Should().OnlyContain(n => n.UserId == Member);
        Received.Select(n => n.Body).Should().Equal(
            "مبروك! بقالك 7 أيام ورا بعض بتيجي الجيم.",
            "مبروك! بقالك 30 يوم ورا بعض بتتمرن.");
    }

    [Fact]
    public async Task A_coach_hears_how_many_stars_they_got_and_not_from_whom()
    {
        await Rate(1);
        await Rate(2);
        await Rate(5);

        Received.Should().OnlyContain(n => n.UserId == Coach && !n.Body.Contains("Ahmed"));
        Received.Select(n => n.Body).Should().Equal("حصلت على تقييم نجمة واحدة.", "حصلت على تقييم نجمتين.", "حصلت على تقييم 5 نجوم.");
    }

    // The gym's owner often coaches too: they hear it once, as the coach.
    [Fact]
    public async Task The_first_months_prize_is_told_once_to_the_member_the_coach_and_the_desk()
    {
        await WinTheFirstMonth(Coach);
        Received.Select(n => n.UserId).Should().Equal(Member, Coach, Desk);

        Received.Clear();
        await WinTheFirstMonth(Desk);
        Received.Select(n => n.UserId).Should().Equal(Member, Desk);

        Received.Clear();
        await WinTheFirstMonth(null);
        Received.Select(n => n.UserId).Should().Equal(Member, Desk);
    }

    [Theory]
    [InlineData(FeatureKeys.PtTrainingPlan)]
    [InlineData(FeatureKeys.GamificationStreaks)]
    [InlineData(FeatureKeys.PtCoachRatings)]
    [InlineData(FeatureKeys.MemFirstMonthChallenge)]
    public async Task A_feature_the_gym_switched_off_sends_nothing(string flag)
    {
        SwitchedOff(flag);

        await (flag switch
        {
            FeatureKeys.PtTrainingPlan => GivePlan(null),
            FeatureKeys.GamificationStreaks => Streak(7, "DailyCheckIn"),
            FeatureKeys.PtCoachRatings => Rate(5),
            _ => WinTheFirstMonth(Coach),
        });

        Received.Should().BeEmpty();
    }
}
