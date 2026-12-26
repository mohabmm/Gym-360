using System.Net;
using System.Net.Http.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// The register endpoint needs no sign-in, so it must never hand out owner, staff or
/// platform-admin accounts, whatever spelling or number the caller sends.
/// </summary>
public sealed class SelfRegistrationRoleIntegrationTests : BaseIntegrationTest
{
    public SelfRegistrationRoleIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Theory]
    [InlineData("PlatformAdmin")]
    [InlineData("4")]
    [InlineData("GymOwner")]
    [InlineData("gymstaff")]
    public async Task Register_with_a_role_not_open_to_self_registration_is_refused(string role)
    {
        var response = await HttpClient.PostAsJsonAsync("api/v1/identity/register", new
        {
            Email = $"role-{Guid.NewGuid():N}@test.com",
            Password = "StrongP@ss123!",
            FirstName = "Ahmed",
            LastName = "Mohamed",
            Phone = "+201234567890",
            Role = role
        });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }
}
