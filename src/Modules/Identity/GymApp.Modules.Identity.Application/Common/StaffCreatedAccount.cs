namespace GymApp.Modules.Identity.Application.Common;

/// <summary>
/// The first password everybody starts with while the "password of their own" switch is off
/// (<see cref="FirstPasswordSettings"/>). It says nothing about who somebody is, so the apps ask
/// for a new one at the first sign-in. This constant is the only place it is written.
/// </summary>
public static class StaffCreatedAccount
{
    public const string DefaultPassword = "12345678";

    public static bool IsShared(string password) => password == DefaultPassword;
}
