namespace GymApp.Modules.Progress.Domain.Enums;

/// <summary>pt.success_stories: a story shows to other members only once staff approve it.</summary>
public enum SuccessStoryStatus
{
    Pending = 0,
    Approved = 1,
    Rejected = 2,
    Withdrawn = 3
}
