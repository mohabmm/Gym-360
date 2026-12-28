using GymApp.Common.Infrastructure.Authentication;

namespace GymApp.Tests.Integration.Access;

/// <summary>What a person's sign-in says about them, whatever gym they are in.</summary>
internal static class SignedIn
{
    public static AccessTokenClaims Member(Guid person) => new(person, "trainee@test.com", "trainee");

    public static AccessTokenClaims Coach(Guid person) => new(person, "trainer@test.com", "trainer");

    public static AccessTokenClaims Desk(string job) => new(Guid.NewGuid(), "desk@test.com", "gym_staff")
    {
        StaffRole = "staff", StaffSubRole = job, PrincipalType = "GymStaff",
    };

    public static AccessTokenClaims Owner(Guid person) => new(person, "owner@test.com", "gym_owner")
    {
        StaffRole = "owner", PrincipalType = "Owner",
    };

    public static AccessTokenClaims Platform(string role) => new(Guid.NewGuid(), $"{role}@test.com", "admin")
    {
        AdminRole = role, PrincipalType = "PlatformAdmin",
    };
}
