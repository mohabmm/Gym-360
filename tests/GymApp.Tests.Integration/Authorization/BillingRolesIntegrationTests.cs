using System.Net;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Authorization;

/// <summary>
/// Who may record and void the gym's payments, and who may see what it and its coaches earn.
/// Where only "gets past authorization" is checked, the handler may still answer 400/404 for the
/// made-up ids used here.
/// </summary>
public sealed class BillingRolesIntegrationTests : GymRolesIntegrationTest
{
    public BillingRolesIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task Payments_RecordVoidAndRevenue_StaffOnly()
    {
        (await Status(Post(Member, "api/v1/billing/payments"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Coach, "api/v1/billing/payments"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, $"api/v1/billing/payments/{Guid.NewGuid()}/void"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Member.GetAsync($"api/v1/billing/revenue?gymId={GymId}"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/billing/plans"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Receptionist, "api/v1/billing/payments"))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    /// <summary>docs/01 "Staff Roles &amp; Permissions": the desk takes payments, and does not see what the gym earns.</summary>
    [Theory]
    [InlineData("revenue")]
    [InlineData("revenue/by-trainer")]
    public async Task GymIncome_ForTheOwnerAndTheManager_NotTheDesk(string page)
    {
        var url = $"api/v1/billing/{page}?gymId={GymId}";

        (await Status(Receptionist.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Manager.GetAsync(url))).Should().Be(HttpStatusCode.OK);
        (await Status(Owner.GetAsync(url))).Should().Be(HttpStatusCode.OK);
        (await Status(Receptionist.GetAsync($"api/v1/billing/members/{Guid.NewGuid()}/payments?gymId={GymId}"))).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task TrainerEarnings_OwnOrTheGymsManagersOnly()
    {
        var url = $"api/v1/billing/trainers/{CoachId}/earnings?gymId={GymId}";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(OtherCoach.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Manager.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }
}
