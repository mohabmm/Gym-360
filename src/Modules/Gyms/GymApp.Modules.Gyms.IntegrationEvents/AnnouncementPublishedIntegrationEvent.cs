using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <summary>An announcement went out for the first time. <paramref name="Audience"/> is one of <see cref="AnnouncementAudiences"/>.</summary>
public sealed record AnnouncementPublishedIntegrationEvent(
    Guid GymId,
    Guid AnnouncementId,
    string Title,
    string Audience = AnnouncementAudiences.All) : IIntegrationEvent;

/// <summary>Who an announcement is for: the names of the Gyms module's TargetAudience.</summary>
public static class AnnouncementAudiences
{
    public const string All = "All";
    public const string Members = "Members";
    public const string Trainers = "Trainers";
    public const string Staff = "Staff";
}
