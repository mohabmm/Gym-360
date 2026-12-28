using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>What a person sees and changes about their own account.</summary>
public sealed class MyAccountIntegrationTests : BaseIntegrationTest
{
    private const string Profile = "api/v1/identity/profile";
    private const string ChangePassword = "api/v1/identity/change-password";
    private const string NewPassword = "Another1Strong!";

    private readonly Guid _gymId = Guid.NewGuid();
    private User _member = default!;
    private HttpClient _me = default!;

    public MyAccountIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _member = await AccountSeed.CreateAsync(
            Factory.Services, UserRole.Trainee, u => u.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainee, Section = "Ladies", MemberNumber = "0007" }));
        _me = CreateTraineeClient(_member.Id, _gymId);
    }

    private Task<HttpResponseMessage> SignInAsync(string password) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email = _member.Email.Value, password });

    [Fact]
    public async Task A_new_password_needs_the_old_one_and_then_replaces_it()
    {
        await _me.PostAsync(ChangePassword, new { currentPassword = "Wrong1Password!", newPassword = NewPassword }).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await SignInAsync(AccountSeed.Password).ShouldBeAsync(HttpStatusCode.OK);

        await _me.PostAsync(ChangePassword, new { currentPassword = AccountSeed.Password, newPassword = NewPassword }).ShouldBeAsync(HttpStatusCode.OK);

        await SignInAsync(AccountSeed.Password).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await SignInAsync(NewPassword).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task A_new_password_signs_the_other_phones_out(bool saysWhichPhone)
    {
        var otherPhone = await SessionAsync();
        var thisPhone = await SessionAsync();

        await _me.PostAsync(ChangePassword, new
        {
            currentPassword = AccountSeed.Password,
            newPassword = NewPassword,
            refreshToken = saysWhichPhone ? thisPhone : null
        }).ShouldBeAsync(HttpStatusCode.OK);

        await ContinueAsync(otherPhone).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await ContinueAsync(thisPhone).ShouldBeAsync(saysWhichPhone ? HttpStatusCode.OK : HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_wrong_old_password_signs_nobody_out()
    {
        var phone = await SessionAsync();

        await _me.PostAsync(ChangePassword, new { currentPassword = "Wrong1Password!", newPassword = NewPassword }).ShouldBeAsync(HttpStatusCode.Unauthorized);

        await ContinueAsync(phone).ShouldBeAsync(HttpStatusCode.OK);
    }

    private async Task<string> SessionAsync() =>
        (await SignInAsync(AccountSeed.Password).DataAsync()).GetProperty("refreshToken").GetString()!;

    private Task<HttpResponseMessage> ContinueAsync(string session) =>
        HttpClient.PostAsync("api/v1/identity/refresh-token", new { refreshToken = session });

    [Fact]
    public async Task A_new_password_is_as_strong_as_one_chosen_at_sign_up()
    {
        await _me.PostAsync(ChangePassword, new { currentPassword = AccountSeed.Password, newPassword = "short12" }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await HttpClient.PostAsync(ChangePassword, new { currentPassword = AccountSeed.Password, newPassword = NewPassword }).ShouldBeAsync(HttpStatusCode.Unauthorized);

        await SignInAsync(AccountSeed.Password).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Editing_the_profile_changes_only_what_was_sent()
    {
        await _me.PutAsJsonAsync(Profile, new { firstName = "Salma", dateOfBirth = "1998-03-04", language = "English" }).ShouldBeAsync(HttpStatusCode.OK);
        await _me.PutAsJsonAsync(Profile, new { lastName = new string('x', 101) }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await _me.PutAsJsonAsync(Profile, new { firstName = "" }).ShouldBeAsync(HttpStatusCode.BadRequest);

        var profile = await _me.GetDataAsync(Profile);
        Text(profile, "firstName").Should().Be("Salma");
        Text(profile, "lastName").Should().Be("Adel");
        Text(profile, "phone").Should().Be(_member.PhoneNumber.Value);
        Text(profile, "dateOfBirth").Should().Be("1998-03-04");
        Text(profile, "gender").Should().Be("Female");
    }

    private static string? Text(JsonElement element, string name) => element.GetProperty(name).GetString();

    [Fact]
    public async Task The_profile_shows_the_members_gym_number_and_their_coach()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        await GymSeed.RegisterAsync(Factory.Services, Guid.NewGuid(), _gymId);
        await CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new CoachClientSeed.CoachClient(_gymId, coach.Id, _member.Id));

        // Signed in, but no gym chosen yet: the coach is still found.
        var gym = (await CreateTraineeClient(_member.Id).GetDataAsync(Profile)).GetProperty("gymMemberships").EnumerateArray().Single();

        gym.GetProperty("gymId").GetGuid().Should().Be(_gymId);
        (Text(gym, "section"), Text(gym, "memberNumber")).Should().Be(("Ladies", "0007"));
        gym.GetProperty("assignedTrainerId").GetGuid().Should().Be(coach.Id);
        Text(gym, "assignedTrainerName").Should().Be("Mona Adel");
    }

    [Fact]
    public async Task The_session_check_gives_back_the_same_person_and_gym_as_signing_in()
    {
        var atSignIn = (await (await SignInAsync(AccountSeed.Password)).DataAsync()).GetProperty("user");
        var now = await _me.GetDataAsync("api/v1/identity/me");

        now.GetRawText().Should().Contain(_member.Id.ToString()).And.Contain(_gymId.ToString());
        now.EnumerateObject().Select(p => p.Name).Should().Contain(atSignIn.EnumerateObject().Select(p => p.Name));
    }

    [Fact]
    public async Task A_consent_can_be_given_taken_back_and_given_again()
    {
        Task Answer(bool isGranted) => _me.PostAsync("api/v1/identity/consent", new { consentType = "Marketing", isGranted, consentText = "Offers by message" }).ShouldBeAsync(HttpStatusCode.OK);
        await Answer(true);
        await Answer(false);
        (await ConsentsAsync()).Should().Equal(("Marketing", false));

        await Answer(true);
        (await ConsentsAsync()).Should().Equal(("Marketing", true));
        (await CreateTraineeClient().GetDataAsync("api/v1/identity/consent")).GetArrayLength().Should().Be(0);
    }

    private async Task<List<(string?, bool)>> ConsentsAsync() =>
        (await _me.GetDataAsync("api/v1/identity/consent")).EnumerateArray()
            .Select(c => (Text(c, "consentType"), c.GetProperty("isGranted").GetBoolean())).ToList();
}
