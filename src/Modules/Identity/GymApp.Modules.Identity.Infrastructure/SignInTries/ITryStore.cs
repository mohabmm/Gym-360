namespace GymApp.Modules.Identity.Infrastructure.SignInTries;

/// <summary>Where the wrong passwords of one account are kept.</summary>
internal interface ITryStore
{
    Task<TimeSpan?> WaitLeftAsync(string account);

    Task<long> CountAsync(string account);

    /// <summary>
    /// Takes the only turn for a moment, or answers false: past the free tries passwords are looked at
    /// one after another, so a hundred sent at once are not all looked at before the wait begins.
    /// </summary>
    Task<bool> TakeTurnAsync(string account);

    /// <summary>One more; returns how many there are.</summary>
    Task<long> AddAsync(string account);

    /// <summary>Starts a wait; one that is running goes on as it was.</summary>
    Task WaitAsync(string account, TimeSpan duration);

    Task ForgetAsync(string account);
}
