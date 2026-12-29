using System.Net;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// "I forgot my password", over HTTP and with the codes in the real database: whoever holds the
/// last code sent sets a new password, once, and nobody else gets in.
/// </summary>
public sealed class PasswordCodeIntegrationTests : BaseIntegrationTest
{
    private const string NewPassword = "Brand-new-pass-1";
    private const string Reset = "api/v1/identity/reset-password";

    private User _member = default!;

    public PasswordCodeIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync() =>
        _member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);

    private Task AskForCodeAsync() =>
        HttpClient.PostAsync("api/v1/identity/forgot-password", new { email = _member.Email.Value }).ShouldBeAsync(HttpStatusCode.OK);

    private Task<HttpResponseMessage> ResetWithAsync(string code) =>
        HttpClient.PostAsync(Reset, new { email = _member.Email.Value, code, newPassword = NewPassword });

    private Task<HttpResponseMessage> SignInAsync(string password) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email = _member.Email.Value, password });

    /// <summary>The codes sent so far, oldest first.</summary>
    private async Task<List<string>> CodesAsync(OtpPurpose purpose = OtpPurpose.PasswordReset)
    {
        using var scope = Factory.Services.CreateScope();
        return await scope.ServiceProvider.GetRequiredService<IdentityDbContext>().OtpCodes
            .Where(c => c.UserId == _member.Id && c.Purpose == purpose)
            .OrderBy(c => c.CreatedAt).Select(c => c.Code).ToListAsync();
    }

    /// <summary>The codes sent so far were sent two minutes earlier than they were.</summary>
    private async Task TwoMinutesPassAsync()
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IdentityDbContext>().OtpCodes
            .Where(c => c.UserId == _member.Id)
            .ExecuteUpdateAsync(c => c.SetProperty(o => o.CreatedAt, o => o.CreatedAt.AddMinutes(-2)));
    }

    private async Task<string> SendAndReadAsync()
    {
        await TwoMinutesPassAsync();
        await AskForCodeAsync();
        return (await CodesAsync())[^1];
    }

    [Fact]
    public async Task The_code_sets_a_new_password_and_the_old_one_stops_working()
    {
        var code = await SendAndReadAsync();

        await ResetWithAsync(code).ShouldBeAsync(HttpStatusCode.OK);

        await SignInAsync(AccountSeed.Password).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await SignInAsync(NewPassword).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Only_the_last_code_sent_works_and_only_once()
    {
        var first = await SendAndReadAsync();
        var second = await SendAndReadAsync();

        (await ResetWithAsync(first).ErrorCodeAsync()).Should().Be("User.InvalidOtp", "a newer code was sent");
        await ResetWithAsync(second).ShouldBeAsync(HttpStatusCode.OK);
        (await ResetWithAsync(second).ErrorCodeAsync()).Should().Be("User.InvalidOtp", "it was used");
        (await ResetWithAsync(first).ErrorCodeAsync()).Should().Be("User.InvalidOtp",
            "using the last code must not bring the one before it back to life");
    }

    [Fact]
    public async Task Another_members_code_or_a_code_for_something_else_does_not_reset_this_password()
    {
        var other = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        await AskForCodeAsync();
        await HttpClient.PostAsync("api/v1/identity/forgot-password", new { email = other.Email.Value });
        await CreateTraineeClient(_member.Id)
            .PostAsync("api/v1/identity/send-otp", new { userId = _member.Id, purpose = "EmailVerification" }).ShouldBeAsync(HttpStatusCode.OK);
        var emailCode = (await CodesAsync(OtpPurpose.EmailVerification)).Single();

        (await ResetWithAsync(emailCode).ErrorCodeAsync()).Should().Be("User.InvalidOtp");
        await ResetWithAsync((await CodesAsync()).Single()).ShouldBeAsync(HttpStatusCode.OK);
        await HttpClient.PostAsync("api/v1/identity/verify-otp",
            new { userId = _member.Id, code = emailCode, purpose = "EmailVerification" }).ShouldBeAsync(HttpStatusCode.OK);
    }

    // N-3: pressed again and again, each press was one more mail.
    [Fact]
    public async Task Pressing_again_at_once_sends_no_second_mail_and_the_first_code_works()
    {
        var code = await SendAndReadAsync();
        await AskForCodeAsync();
        await AskForCodeAsync();

        (await CodesAsync()).Should().Equal(code);
        await ResetWithAsync(code).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Nobody_can_ask_for_more_than_five_codes_an_hour()
    {
        for (var i = 0; i < 7; i++)
            await SendAndReadAsync();

        (await CodesAsync()).Should().HaveCount(5, "each code is five more guesses, and one more mail in the inbox");
    }

    // Anybody signed in could fill another person's inbox with codes, and use up their five an hour.
    [Fact]
    public async Task Nobody_can_have_codes_sent_to_somebody_else()
    {
        await CreateTraineeClient(Guid.NewGuid())
            .PostAsync("api/v1/identity/send-otp", new { userId = _member.Id, purpose = "PasswordReset" }).ShouldBeAsync(HttpStatusCode.Forbidden);

        (await CodesAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task An_imported_member_without_a_password_is_told_the_sign_in_is_wrong_and_can_set_one()
    {
        using (var scope = Factory.Services.CreateScope())
            await scope.ServiceProvider.GetRequiredService<IdentityDbContext>().Users
                .Where(u => u.Id == _member.Id).ExecuteUpdateAsync(set => set.SetProperty(u => u.PasswordHash, ""));

        await SignInAsync("").ShouldBeAsync(HttpStatusCode.BadRequest);
        await SignInAsync("anything").ShouldBeAsync(HttpStatusCode.Unauthorized);

        await ResetWithAsync(await SendAndReadAsync()).ShouldBeAsync(HttpStatusCode.OK);
        await SignInAsync(NewPassword).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Theory]
    [InlineData("", "123456", NewPassword)]
    [InlineData("a@b.com", "12345", NewPassword)]
    [InlineData("a@b.com", "123456", "short")]
    public async Task A_half_filled_reset_form_is_refused(string email, string code, string newPassword) =>
        await HttpClient.PostAsync(Reset, new { email, code, newPassword }).ShouldBeAsync(HttpStatusCode.BadRequest);
}
