using FluentValidation;
using GymApp.Common.Application.Behaviors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;

namespace GymApp.Tests.Application.Common;

/// <summary>Rules every request goes through before a handler, whatever the feature.</summary>
public sealed class RequestPipelineTests
{
    public sealed record Sell(int Sessions, string Name) : ICommand<string>;

    private sealed class SessionsRule : AbstractValidator<Sell>
    {
        public SessionsRule() => RuleFor(x => x.Sessions).GreaterThan(0).WithMessage("Sell at least one session.");
    }

    private sealed class NameRule : AbstractValidator<Sell>
    {
        public NameRule() => RuleFor(x => x.Name).NotEmpty();
    }

    private static Task<string> Send(Sell command, Action handled) =>
        new ValidationBehavior<Sell, string>([new SessionsRule(), new NameRule()])
            .Handle(command, () => { handled(); return Task.FromResult("sold"); }, default);

    [Fact]
    public async Task A_good_request_reaches_its_handler()
    {
        var handled = 0;

        (await Send(new Sell(12, "Ahmed"), () => handled++)).Should().Be("sold");

        handled.Should().Be(1);
    }

    [Fact]
    public async Task A_wrong_request_never_reaches_it_and_every_wrong_field_is_named()
    {
        var handled = 0;

        var send = () => Send(new Sell(0, ""), () => handled++);

        var errors = (await send.Should().ThrowAsync<GymApp.Common.Application.Exceptions.ValidationException>()).Which.Errors.ToList();
        errors.Should().HaveCount(2).And.OnlyContain(e => e.Code == "VALIDATION_ERROR");
        errors[0].Name.Should().Be("Sell at least one session.");
        handled.Should().Be(0);
    }

    // Reading the answer of a failed step must fail loudly, never pass on an empty value.
    [Fact]
    public void A_failed_result_has_no_value_to_read()
    {
        var failed = Result.Failure<string>(new Error("X", "no"));

        failed.Invoking(r => r.Value).Should().Throw<InvalidOperationException>();
    }

    // Older app builds still ask with the old names. A name that maps to the wrong switch would show
    // a gym a feature it does not have.
    [Theory]
    [InlineData("session_packages", FeatureKeys.PtPackages)]
    [InlineData("payment_recording", FeatureKeys.GymFinance)]
    [InlineData("session_logging", FeatureKeys.PtDualSessionLogging)]
    [InlineData("progress_photos", FeatureKeys.ProgressPhotos)]
    [InlineData("meal_plans", FeatureKeys.Nutrition)]
    [InlineData("inbody_integration", FeatureKeys.ProgressInBody)]
    public void An_old_feature_name_follows_its_switch(string code, string flag)
    {
        LegacyFeatureMap.Lookup(code).Should().Be((LegacyFeatureMap.Kind.Flag, flag));
        var onlyThis = new GymFeatureFlags(Guid.NewGuid(), "custom", [new ResolvedFlag(flag, true, FlagSource.Override, false)]);
        var allOff = new GymFeatureFlags(Guid.NewGuid(), "custom", []);

        LegacyFeatureMap.EnabledLegacyCodes(onlyThis).Should().Contain([code, "member_management"]);
        LegacyFeatureMap.EnabledLegacyCodes(allOff).Should().NotContain(code).And.Contain("member_management");
    }

    [Fact]
    public void An_unknown_old_name_is_not_a_feature()
    {
        LegacyFeatureMap.Lookup("member_management").Kind.Should().Be(LegacyFeatureMap.Kind.AlwaysOn);
        LegacyFeatureMap.Lookup("early_session_start").Kind.Should().Be(LegacyFeatureMap.Kind.Unmapped);
    }

    [Theory]
    [InlineData("image/jpeg", ".jpg")]
    [InlineData("image/png", ".png")]
    [InlineData("image/webp", ".webp")]
    public void A_stored_photo_opens_as_the_type_it_was(string type, string extension)
    {
        var key = MediaRules.NewKey(Guid.NewGuid(), "progress-photos", type);

        key.Should().EndWith(extension);
        MediaRules.ContentTypeOf(key).Should().Be(type);
    }

    [Theory]
    [InlineData("audio/mp4")]
    [InlineData("audio/ogg")]
    [InlineData("audio/webm")]
    [InlineData("audio/wav")]
    [InlineData("audio/mpeg")]
    [InlineData("audio/aac")]
    public void A_stored_recording_plays_as_the_type_it_was(string type) =>
        AudioRules.ContentTypeOf(AudioRules.NewKey(Guid.NewGuid(), "voice-notes", type)).Should().Be(type);
}
