using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Identity.IntegrationEvents;

namespace GymApp.Tests.Application.Communication;

/// <summary>Reception gave a member or a coach a new password: they read about it once they are back in the app.</summary>
public sealed class NewPasswordNoticeTests : NoticesTest
{
    private Task GivenAsync(string utc) =>
        new FirstPasswordGivenIntegrationEventHandler(Notifier).Handle(
            new FirstPasswordGivenIntegrationEvent(Member, Gym, DateTime.Parse(utc, null, System.Globalization.DateTimeStyles.RoundtripKind)), CancellationToken.None);

    [Fact]
    public async Task They_read_who_gave_it_and_when_on_the_gyms_clock()
    {
        await GivenAsync("2026-12-28T22:05:00Z");

        var notice = Received.Should().ContainSingle().Subject;
        notice.UserId.Should().Be(Member);
        notice.TextFor("ar").Body.Should().Contain("الاستقبال").And.Contain("29/12/2026").And.Contain("12:05 ص");
        notice.TextFor("en").Body.Should().Contain("Reception").And.Contain("Dec 29, 2026").And.Contain("12:05 AM");
    }

    [Fact]
    public async Task An_afternoon_reads_as_one()
    {
        await GivenAsync("2026-12-28T13:30:00Z");

        Received.Single().TextFor("ar").Body.Should().Contain("3:30 م");
    }

    // Their phones were signed out a moment ago: a push would reach a phone that may be somebody else's by now.
    [Fact]
    public async Task No_phone_rings()
    {
        await GivenAsync("2026-12-28T13:30:00Z");

        await Push.DidNotReceiveWithAnyArgs().SendAsync(default, default!, default);
    }
}
