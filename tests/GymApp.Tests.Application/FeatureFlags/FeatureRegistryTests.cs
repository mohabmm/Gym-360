using GymApp.Common.Application.FeatureFlags;

namespace GymApp.Tests.Application.FeatureFlags;

public class FeatureRegistryTests
{
    private static readonly string[] PtModuleOn =
    {
        FeatureKeys.PtTrialSessions,
        FeatureKeys.PtProgressMeasurements,
        FeatureKeys.PtTrialEndAlerts,
        FeatureKeys.PtPackages,
        FeatureKeys.PtDualSessionLogging,
        FeatureKeys.PtRenewalReminders,
        FeatureKeys.PtOwnerDashboard,
        FeatureKeys.PtTrialRecap,
        FeatureKeys.PtPackageInterest,
        FeatureKeys.PtTrialFollowUps,
        FeatureKeys.PtExerciseProgress,
        FeatureKeys.PtTrainingPlan,
        FeatureKeys.PtPlanAssignment,
        FeatureKeys.PtDeskCorrections,
    };

    [Fact]
    public void Keys_are_unique()
    {
        FeatureRegistry.All.Select(d => d.Key).Should().OnlyHaveUniqueItems();
    }

    [Fact]
    public void Pt_module_turns_on_exactly_the_agreed_pt_features_and_settings()
    {
        FeatureRegistry.PtModuleDefaults.Should().BeEquivalentTo(PtModuleOn);
    }

    [Theory]
    [InlineData(FeatureKeys.PtMonthlyReport)]
    [InlineData(FeatureKeys.PtCoachRatings)]
    [InlineData(FeatureKeys.PtCoachPerformance)]
    public void Later_pt_features_are_off_in_pt_module(string key)
    {
        FeatureRegistry.Find(key)!.InPtModule.Should().BeFalse();
    }

    [Theory]
    [InlineData(FeatureKeys.PtAutoExpiry)]
    [InlineData(FeatureKeys.PtLateCancelPaysCoach)]
    public void Settings_are_off_in_both_presets(string key)
    {
        var def = FeatureRegistry.Find(key)!;

        def.Kind.Should().Be(FeatureKind.Setting);
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("settings keep their default even in the all-features preset");
    }

    // The owner's words: reception itself puts a wrong sale or session right. A gym may leave it to the manager.
    [Fact]
    public void Reception_may_correct_sales_and_sessions_in_every_gym_unless_it_is_switched_off()
    {
        var def = FeatureRegistry.Find(FeatureKeys.PtDeskCorrections)!;

        def.Kind.Should().Be(FeatureKind.Setting);
        def.InPtModule.Should().BeTrue();
        def.InBusiness.Should().BeTrue();
    }

    [Fact]
    public void Business_preset_turns_on_every_feature_except_opt_in_pilots()
    {
        FeatureRegistry.All
            .Where(d => d.Kind == FeatureKind.Feature && !d.OptIn)
            .Should().OnlyContain(d => d.InBusiness);
    }

    [Fact]
    public void Training_plan_is_on_in_pt_module_and_business()
    {
        var def = FeatureRegistry.Find(FeatureKeys.PtTrainingPlan)!;
        def.InPtModule.Should().BeTrue();
        def.InBusiness.Should().BeTrue();
    }

    [Fact]
    public void First_month_challenge_is_off_in_every_preset()
    {
        var def = FeatureRegistry.Find(FeatureKeys.MemFirstMonthChallenge)!;
        def.Kind.Should().Be(FeatureKind.Feature);
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("pilots are switched on per gym by the Super Admin");
    }

    [Fact]
    public void Starter_plan_is_an_opt_in_pilot_off_in_every_preset()
    {
        var def = FeatureRegistry.Find(FeatureKeys.PtStarterPlan)!;
        def.Kind.Should().Be(FeatureKind.Feature);
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("pilots are switched on per gym by the Super Admin");
    }

    [Theory]
    [InlineData(FeatureKeys.PtStrengthWins)]
    [InlineData(FeatureKeys.PtGoalRoadmap)]
    [InlineData(FeatureKeys.PtSuccessStories)]
    [InlineData(FeatureKeys.PtVoiceSessionLog)]
    public void Progress_conversion_pilots_are_opt_in_and_off_in_every_preset(string key)
    {
        var def = FeatureRegistry.Find(key)!;
        def.Module.Should().Be("pt");
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("the Super Admin turns them on per gym");
        def.Apps.Should().HaveFlag(FeatureApps.Trainee);
    }

    [Fact]
    public void Price_sheet_scan_is_a_staff_only_opt_in_pilot()
    {
        var def = FeatureRegistry.Find(FeatureKeys.PtPackageScan)!;
        def.Module.Should().Be("pt");
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("the Super Admin turns it on per gym");
        def.Apps.Should().Be(FeatureApps.StaffMobile | FeatureApps.StaffWeb);
    }

    [Theory]
    [InlineData(FeatureKeys.PtPlanFourWeeks)]
    [InlineData(FeatureKeys.PtPlanThreeDays)]
    public void Plan_length_flags_are_opt_in_off_in_every_preset(string key)
    {
        var def = FeatureRegistry.Find(key)!;
        def.Kind.Should().Be(FeatureKind.Feature);
        def.Module.Should().Be("pt");
        def.InPtModule.Should().BeFalse();
        def.InBusiness.Should().BeFalse("plans are one week unless the Super Admin turns a length on");
    }

    [Fact]
    public void Every_key_constant_is_registered()
    {
        var constants = typeof(FeatureKeys).GetFields()
            .Where(f => f.IsLiteral)
            .Select(f => (string)f.GetRawConstantValue()!);

        constants.Should().OnlyContain(k => FeatureRegistry.IsKnown(k));
    }

    [Fact]
    public void Every_flag_has_english_and_arabic_text()
    {
        FeatureRegistry.All.Should().OnlyContain(d =>
            !string.IsNullOrWhiteSpace(d.Text.NameEn) && !string.IsNullOrWhiteSpace(d.Text.NameAr)
            && !string.IsNullOrWhiteSpace(d.Text.DescriptionEn) && !string.IsNullOrWhiteSpace(d.Text.DescriptionAr));
    }

    [Theory]
    [InlineData("session_packages", FeatureKeys.PtPackages)]
    [InlineData("progress_tracking", FeatureKeys.PtProgressMeasurements)]
    [InlineData("class_management", FeatureKeys.Classes)]
    [InlineData("nutrition_tracking", FeatureKeys.Nutrition)]
    public void Legacy_plan_codes_map_to_flags(string legacyCode, string expectedKey)
    {
        var (kind, key) = LegacyFeatureMap.Lookup(legacyCode);

        kind.Should().Be(LegacyFeatureMap.Kind.Flag);
        key.Should().Be(expectedKey);
    }

    [Fact]
    public void Core_legacy_codes_are_always_on_and_testing_mode_is_unmapped()
    {
        LegacyFeatureMap.Lookup("member_management").Kind.Should().Be(LegacyFeatureMap.Kind.AlwaysOn);
        LegacyFeatureMap.Lookup("early_session_start").Kind.Should().Be(LegacyFeatureMap.Kind.Unmapped);
    }
}
