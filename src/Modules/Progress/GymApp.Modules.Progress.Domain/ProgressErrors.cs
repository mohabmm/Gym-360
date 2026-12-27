using GymApp.Common.Domain;

namespace GymApp.Modules.Progress.Domain;

public static class ProgressErrors
{
    public static readonly Error MetricEntryNotFound = new(
        "Progress.MetricEntryNotFound",
        "The body metric entry was not found.");

    public static readonly Error PhotoNotFound = new(
        "Progress.PhotoNotFound",
        "The progress photo was not found.");

    public static readonly Error StreakNotFound = new(
        "Progress.StreakNotFound",
        "The streak was not found.");

    public static readonly Error DuplicateMetricEntry = new(
        "Progress.DuplicateMetricEntry",
        "A body metric entry already exists for this user on this date.");

    /// <summary>The coach records measurements at the member's first check-in only; later ones come from the member.</summary>
    public static readonly Error CoachFirstMeasurementOnly = new(
        "Progress.CoachMeasurement.Forbidden",
        "The coach records measurements at the first session only. The member logs the next ones from their app.");

    public static readonly Error PhotoLimitReached = new(
        "Progress.PhotoLimitReached",
        "The photo storage limit has been reached.");

    public static readonly Error InvalidPhotoAngle = new(
        "Progress.InvalidPhotoAngle",
        "The photo angle must be Front, Side or Back.");

    public static readonly Error InvalidBodyFatPercentage = new(
        "Progress.InvalidBodyFatPercentage",
        "Body fat percentage must be between 0 and 100.");

    public static readonly Error InvalidWeight = new(
        "Progress.InvalidWeight",
        "Weight must be greater than zero.");

    public static readonly Error InvalidHeight = new(
        "Progress.InvalidHeight",
        "Height must be between 50 and 250 cm.");

    public static readonly Error InvalidBodyComposition = new(
        "Progress.InvalidBodyComposition",
        "Muscle mass and body water must be greater than zero and less than the body weight.");

    public static readonly Error EmptyInBodyScan = new(
        "Progress.EmptyInBodyScan",
        "An InBody scan needs at least one value.");

    public static readonly Error NotClientOfTrainer = new(
        "Progress.NotClientOfTrainer.Forbidden",
        "You can view or record progress only for your own clients.");

    public static readonly Error InvalidTargetWeight = new(
        "Progress.InvalidTargetWeight",
        "Target weight must be greater than zero and at most 500 kg.");

    public static readonly Error InvalidGoal = new(
        "Progress.InvalidGoal",
        "Goal must be LoseFat, BuildMuscle or GeneralFitness.");

    public static readonly Error InvalidGoalEvent = new(
        "Progress.InvalidGoalEvent",
        "Event must be Wedding, Summer, Ramadan, Health or Other.");

    public static readonly Error InvalidGoalEventDate = new(
        "Progress.InvalidGoalEventDate",
        "The event date must be in the future and at most two years away.");

    public static readonly Error InvalidGoalEventLabel = new(
        "Progress.InvalidGoalEventLabel",
        "The event name can be at most 40 characters.");

    public static readonly Error InvalidExpectedChange = new(
        "Progress.InvalidExpectedChange",
        "The expected change must be between 0 and 50 kg, with the minimum not above the maximum.");

    public static readonly Error ExpectedChangeCoachOnly = new(
        "Progress.ExpectedChange.Forbidden",
        "Only the coach sets the expected result.");

    public static readonly Error StoryNotFound = new(
        "Progress.StoryNotFound",
        "The success story was not found.");

    public static readonly Error StoryPhotoNotFound = new(
        "Progress.StoryPhotoNotFound",
        "Pick two different uploaded photos of your own.");

    public static readonly Error StoryPhotosTooClose = new(
        "Progress.StoryPhotosTooClose",
        "The before and after photos must be at least 4 weeks apart, before first.");

    public static readonly Error StoryConsentRequired = new(
        "Progress.StoryConsentRequired",
        "You must agree to share the photos with other members.");

    public static readonly Error StoryNotPending = new(
        "Progress.StoryNotPending",
        "Only a story waiting for review can be approved or rejected.");

    public static readonly Error StoryAlreadyShared = new(
        "Progress.StoryAlreadyShared.Conflict",
        "You already have a story waiting for review or shown. Withdraw it to share a new one.");
}
