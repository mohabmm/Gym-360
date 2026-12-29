using System.Net;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>X-20: a member who deleted their account is marked, gets nothing sold, and can come back as somebody new.</summary>
public sealed class DeletedAccountAtTheDeskTests : BaseIntegrationTest
{
    private Guid _gymId;
    private User _gone = default!;
    private HttpClient _desk = default!;

    public DeletedAccountAtTheDeskTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        _gone = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, user =>
        {
            user.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainee, MemberNumber = "0007" });
            user.MarkDeleted();
        });
        await PtTestGym.AddMemberAsync(Factory.Services, _gymId, _gone.Id);
        _desk = CreateStaffClient(gymId: _gymId);
    }

    [Fact]
    public async Task Nothing_is_sold_to_a_member_who_deleted_their_account()
    {
        var sale = _desk.PostAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = Guid.NewGuid(), memberId = _gone.Id, sessionCount = 2, isTrial = true,
        });

        await sale.ShouldBeAsync(HttpStatusCode.Conflict);
        (await sale.ErrorCodeAsync()).Should().Be("Billing.MemberDeletedAccount.Conflict");
    }

    [Fact]
    public async Task A_new_password_is_refused_with_the_reason()
    {
        var asked = _desk.PostAsync($"api/v1/identity/users/{_gone.Id}/first-password", new { });

        await asked.ShouldBeAsync(HttpStatusCode.Forbidden);
        (await asked.ErrorCodeAsync()).Should().Be("User.AccountDeleted");
    }

    [Fact]
    public async Task The_desk_makes_a_new_account_on_the_same_phone_and_email_and_the_old_one_stays_closed()
    {
        var details = new { firstName = "Mona", lastName = "Adel", phone = _gone.PhoneNumber.Value, email = _gone.Email.Value };

        var added = await (await _desk.PostAsync("api/v1/identity/users/staff-create", details)).DataAsync(HttpStatusCode.Created);

        added.GetProperty("userId").GetGuid().Should().NotBe(_gone.Id);
        var old = await AccountSeed.FindAsync(Factory.Services, _gone.Id);
        old!.Status.Should().Be(UserStatus.Deleted);
        old.PhoneNumber.Should().NotBe(_gone.PhoneNumber);
        old.Email.Should().NotBe(_gone.Email);
        await HttpClient.PostAsync("api/v1/identity/login", new { email = details.email, password = added.GetProperty("initialPassword").GetString() })
            .ShouldBeAsync(HttpStatusCode.OK);
    }
}
