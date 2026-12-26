namespace GymApp.Modules.Identity.Shared;

/// <summary>What <see cref="IUserProfileUpdater.UpdateAsync"/> did. Only <see cref="Updated"/> saves anything.</summary>
public enum UserProfileUpdateOutcome
{
    Updated = 0,

    /// <summary>No user has this id.</summary>
    UserNotFound = 1,

    /// <summary>The phone is not a phone number, even after normalising local and Arabic-digit forms.</summary>
    InvalidPhone = 2,

    /// <summary>Another account already uses the new phone number.</summary>
    PhoneTaken = 3
}
