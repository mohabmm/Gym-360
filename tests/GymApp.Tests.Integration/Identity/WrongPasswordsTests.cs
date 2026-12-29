using System.Net;
using System.Text.Json;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.SignInTries;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using NSubstitute;
using StackExchange.Redis;

namespace GymApp.Tests.Integration.Identity;

/// <summary>X-21: passwords could be guessed for ever. One account waits; the rest of the gym does not.</summary>
public sealed class WrongPasswordsTests : BaseIntegrationTest
{
    public WrongPasswordsTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private Task<User> MemberAsync() => AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);

    private Task<HttpResponseMessage> SignInAsync(string email, string password = AccountSeed.Password) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email, password });

    private async Task GuessAsync(string email, int times)
    {
        for (var i = 0; i < times; i++)
            await SignInAsync(email, $"guess-{i}").ShouldBeAsync(HttpStatusCode.Unauthorized);
    }

    private static async Task ShouldWaitAsync(Task<HttpResponseMessage> call, int minutes)
    {
        await call.ShouldBeAsync(HttpStatusCode.TooManyRequests);
        var error = JsonDocument.Parse(await (await call).Content.ReadAsStringAsync()).RootElement.GetProperty("errors")[0];
        error.GetProperty("code").GetString().Should().Be("User.TooManyTries");
        error.GetProperty("meta").GetProperty("waitMinutes").GetInt32().Should().Be(minutes);
    }

    /// <summary>The wait is over: Redis drops its key by itself.</summary>
    private async Task WaitIsOverAsync()
    {
        var redis = GetService<IConnectionMultiplexer>();
        foreach (var kind in new[] { "wait", "turn" })
        {
            await foreach (var key in redis.GetServers()[0].KeysAsync(pattern: $"identity:sign-in-{kind}:*"))
                await redis.GetDatabase().KeyDeleteAsync(key);
        }
    }

    [Fact]
    public async Task After_eight_wrong_passwords_that_account_waits_and_nobody_else_on_the_same_network()
    {
        var (guessed, neighbour) = (await MemberAsync(), await MemberAsync());
        await GuessAsync(guessed.Email.Value, SignInWait.FreeTries);

        await ShouldWaitAsync(SignInAsync(guessed.Email.Value), minutes: 1);
        await ShouldWaitAsync(SignInAsync(guessed.Email.Value.ToUpperInvariant()), minutes: 1);
        await SignInAsync(neighbour.Email.Value).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task The_right_password_works_after_the_wait_and_the_count_starts_again()
    {
        var member = await MemberAsync();
        await GuessAsync(member.Email.Value, SignInWait.FreeTries);
        await WaitIsOverAsync();

        await SignInAsync(member.Email.Value).ShouldBeAsync(HttpStatusCode.OK);
        await GuessAsync(member.Email.Value, SignInWait.FreeTries - 1);
        await SignInAsync(member.Email.Value).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task The_wait_grows_while_somebody_goes_on_guessing()
    {
        var member = await MemberAsync();
        await GuessAsync(member.Email.Value, SignInWait.FreeTries);
        await WaitIsOverAsync();
        await GuessAsync(member.Email.Value, 1);

        await ShouldWaitAsync(SignInAsync(member.Email.Value), minutes: 2);
        new[] { 7, 8, 9, 10, 11, 500 }.Select(n => SignInWait.After(n)?.TotalMinutes).Should().Equal(null, 1, 2, 5, 5, 5);
    }

    // Sent together with the ones that started the wait: they were looked at before it, and must not make it longer.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Wrong_passwords_that_arrive_during_a_wait_do_not_make_it_longer(bool withRedis)
    {
        var redis = withRedis ? GetService<IConnectionMultiplexer>() : Down();
        var tries = new WrongPasswordTries(new RedisTryStore(redis), new MemoryTryStore(), NullLogger<WrongPasswordTries>.Instance);
        var email = $"{Guid.NewGuid():N}@test.local";

        for (var i = 0; i < SignInWait.FreeTries + 5; i++)
            await tries.WrongAsync(email);

        (await tries.BeginAsync(email))!.Value.TotalSeconds.Should().BeInRange(30, 60);
    }

    private static IConnectionMultiplexer Down()
    {
        var down = Substitute.For<IConnectionMultiplexer>();
        down.GetDatabase(Arg.Any<int>(), Arg.Any<object>())
            .Returns(_ => throw new RedisConnectionException(ConnectionFailureType.UnableToConnect, "down"));
        return down;
    }

    [Fact]
    public async Task An_email_nobody_has_gets_the_same_answers()
    {
        await GuessAsync("nobody-at-all@test.local", SignInWait.FreeTries);

        await ShouldWaitAsync(SignInAsync("nobody-at-all@test.local"), minutes: 1);
    }

    [Fact]
    public async Task A_hundred_guesses_at_the_same_moment_are_not_a_hundred_looks()
    {
        var member = await MemberAsync();
        await GuessAsync(member.Email.Value, SignInWait.FreeTries);
        await WaitIsOverAsync();

        var answers = await Task.WhenAll(Enumerable.Range(0, 30).Select(i => SignInAsync(member.Email.Value, $"burst-{i}")));

        answers.Count(a => a.StatusCode == HttpStatusCode.Unauthorized).Should().Be(1);
    }

    // They forgot it, tried until they were told to wait, and are standing at the desk.
    [Fact]
    public async Task A_new_password_from_reception_works_at_once()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee,
            u => u.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainee, MemberNumber = "M-1" }));
        await GuessAsync(member.Email.Value, SignInWait.FreeTries);

        var given = await (await CreateStaffClient(gymId: gymId)
            .PostAsync($"api/v1/identity/users/{member.Id}/first-password", new { })).DataAsync();

        await SignInAsync(member.Email.Value, given.GetProperty("initialPassword").GetString()!).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Without_redis_people_sign_in_and_wrong_passwords_are_still_counted()
    {
        var tries = new WrongPasswordTries(new RedisTryStore(Down()), new MemoryTryStore(), NullLogger<WrongPasswordTries>.Instance);

        for (var i = 0; i < SignInWait.FreeTries; i++)
        {
            (await tries.BeginAsync("sara@test.local")).Should().BeNull();
            await tries.WrongAsync("sara@test.local");
        }

        (await tries.BeginAsync("SARA@test.local"))!.Value.TotalSeconds.Should().BeInRange(50, 60);
        (await tries.BeginAsync("omar@test.local")).Should().BeNull();
        await tries.ForgetAsync("sara@test.local");
        (await tries.BeginAsync("sara@test.local")).Should().BeNull();
    }
}
