namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A member's run of days in a row, of check-ins ("DailyCheckIn") or of workouts.</summary>
internal sealed record ReachedStreak(int Days, string Type)
{
    public bool IsOfCheckIns => Type == "DailyCheckIn";
}
