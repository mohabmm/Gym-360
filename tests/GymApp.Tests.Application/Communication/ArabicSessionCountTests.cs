using FluentAssertions;
using GymApp.Modules.Communication.Application.Notifications;

namespace GymApp.Tests.Application.Communication;

/// <summary>The usual packages are 8 and 12 sessions: "8 حصة" reads as broken Arabic on the coach's phone.</summary>
public sealed class ArabicSessionCountTests
{
    [Theory]
    [InlineData(1, "حصة واحدة")]
    [InlineData(2, "حصتين")]
    [InlineData(8, "8 حصص")]
    [InlineData(10, "10 حصص")]
    [InlineData(12, "12 حصة")]
    [InlineData(103, "103 حصص")]
    public void The_coach_and_the_desk_read_the_number_of_sessions_in_proper_Arabic(int sessions, string words)
    {
        PtNotificationTexts.RenewalReminderForStaff("منى", sessions).BodyAr.Should().Contain(words);
        PtConversionTexts.InterestForStaff("منى", sessions).BodyAr.Should().Contain(words);
        PtConversionTexts.InterestForStaff("منى", sessions, "باقة").BodyAr.Should().Contain(words);
    }
}
