using FluentAssertions;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Communication;

/// <summary>Each person's own switches: which notices they want, how, and the hours they want quiet.</summary>
public sealed class NotificationPreferenceTests
{
    private static NotificationPreference Preference() => NotificationPreference.Create(Guid.NewGuid());

    [Fact]
    public void Everything_is_on_until_the_person_switches_it_off()
    {
        var preference = Preference();

        foreach (var type in Enum.GetValues<NotificationType>())
            (preference.IsPushEnabled(type), preference.IsInAppEnabled(type), preference.IsEnabled(type)).Should().Be((true, true, true));
    }

    [Theory]
    [InlineData(true, false, true)]
    [InlineData(false, true, true)]
    [InlineData(false, false, false)]
    public void A_notice_is_off_only_when_both_its_switches_are_off(bool push, bool inApp, bool enabled)
    {
        var preference = Preference();

        preference.SetPreference(NotificationType.PackageLow, push, inApp);

        preference.IsPushEnabled(NotificationType.PackageLow).Should().Be(push);
        preference.IsInAppEnabled(NotificationType.PackageLow).Should().Be(inApp);
        preference.IsEnabled(NotificationType.PackageLow).Should().Be(enabled);
        preference.IsPushEnabled(NotificationType.Message).Should().BeTrue("the other switches are not touched");
        preference.Preferences.Should().ContainSingle(p => p.NotificationType == NotificationType.PackageLow);
    }

    // Quiet from 11 at night to 8 in the morning crosses midnight; an afternoon nap does not.
    [Theory]
    [InlineData(23, 8, 23, true)]
    [InlineData(23, 8, 2, true)]
    [InlineData(23, 8, 8, true)]
    [InlineData(23, 8, 12, false)]
    [InlineData(23, 8, 22, false)]
    [InlineData(14, 16, 15, true)]
    [InlineData(14, 16, 13, false)]
    [InlineData(14, 16, 17, false)]
    public void Quiet_hours_may_cross_midnight(int from, int to, int now, bool quiet)
    {
        var preference = Preference();
        preference.SetQuietHours(new TimeOnly(from, 0), new TimeOnly(to, 0));

        preference.IsInQuietHours(new TimeOnly(now, 0)).Should().Be(quiet);
    }

    [Fact]
    public void Without_both_ends_there_are_no_quiet_hours()
    {
        var preference = Preference();
        preference.IsInQuietHours(new TimeOnly(3, 0)).Should().BeFalse();

        preference.SetQuietHours(new TimeOnly(23, 0), null);

        preference.IsInQuietHours(new TimeOnly(23, 30)).Should().BeFalse();
    }

    [Fact]
    public void A_new_notification_is_unread_and_reading_it_again_keeps_the_first_time()
    {
        var notification = Notification.Create(
            new NotificationDetails { UserId = Guid.NewGuid(), Type = NotificationType.PackageLow, GymId = null, Data = null }, "3 left", "Renew");
        (notification.IsRead, notification.IsPushSent).Should().Be((false, false));

        notification.MarkAsRead();
        var readAt = notification.ReadAt;
        notification.MarkAsRead();

        (notification.IsRead, notification.ReadAt).Should().Be((true, readAt));
    }
}
