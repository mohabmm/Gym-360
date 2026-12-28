using System.Net;
using System.Net.Http.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Authorization;

/// <summary>
/// One gym and everybody who can be signed in to it, for tests that ask the same thing as each of them.
/// </summary>
public abstract class GymRolesIntegrationTest : BaseIntegrationTest
{
    protected GymRolesIntegrationTest(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    protected Guid GymId { get; } = Guid.NewGuid();
    protected Guid CoachId { get; } = Guid.NewGuid();

    protected HttpClient Member => CreateTraineeClient(Guid.NewGuid(), GymId);
    protected HttpClient Coach => CreateTrainerClient(CoachId, GymId);
    protected HttpClient OtherCoach => CreateTrainerClient(Guid.NewGuid(), GymId);
    protected HttpClient Receptionist => CreateAuthenticatedClient(
        new TestPrincipal("gym_staff") { GymId = GymId, StaffRole = "staff", StaffSubRole = "Receptionist" });
    protected HttpClient Manager => CreateAuthenticatedClient(
        new TestPrincipal("gym_staff") { GymId = GymId, StaffRole = "staff", StaffSubRole = "Manager" });
    protected HttpClient Owner => CreateGymOwnerClient(gymId: GymId);
    protected HttpClient Admin => CreateAdminClient();

    protected static async Task<HttpStatusCode> Status(Task<HttpResponseMessage> call) => (await call).StatusCode;

    protected static Task<HttpResponseMessage> Post(HttpClient client, string url, object? body = null) =>
        client.PostAsJsonAsync(url, body ?? new { });

    protected static Task<HttpResponseMessage> Put(HttpClient client, string url, object? body = null) =>
        client.PutAsJsonAsync(url, body ?? new { });
}
