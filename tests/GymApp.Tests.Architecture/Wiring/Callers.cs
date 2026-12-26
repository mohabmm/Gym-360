using System.Security.Claims;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>Signed-in callers, with the claims the API puts in their tokens.</summary>
internal static class Callers
{
    public static ClaimsPrincipal Member(Guid userId) => SignedIn(userId, ("role", "trainee"));

    public static ClaimsPrincipal Coach(Guid userId) => SignedIn(userId, ("role", "trainer"));

    public static ClaimsPrincipal Staff(Guid gymId) =>
        SignedIn(Guid.NewGuid(), ("role", "gym_staff"), ("staffRole", "receptionist"), ("gymId", gymId.ToString()));

    public static ClaimsPrincipal SignedIn(Guid userId, params (string Type, string Value)[] claims) =>
        new(new ClaimsIdentity(
            claims.Select(c => new Claim(c.Type, c.Value)).Append(new Claim("sub", userId.ToString())), "test"));
}
