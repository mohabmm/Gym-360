namespace GymApp.Modules.Identity.Application.Contracts;

/// <summary>
/// Counts wrong passwords for one account, by the email that is typed: never by the network, since a
/// whole gym signs in from one. An email nobody has is counted the same, so the answer does not tell
/// whether it exists.
/// </summary>
public interface ISignInTries
{
    /// <summary>Before a password is looked at. How long to wait first, or null to go on.</summary>
    Task<TimeSpan?> BeginAsync(string email, CancellationToken cancellationToken = default);

    Task WrongAsync(string email, CancellationToken cancellationToken = default);

    /// <summary>They are in, or have a new password: the count starts again.</summary>
    Task ForgetAsync(string email, CancellationToken cancellationToken = default);
}
