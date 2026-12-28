using System.Net;
using GymApp.Common.Application.Exceptions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// The gym's row holds its whole member list, and the front desk, the owner and the import all write
/// it. Nobody may disappear from the list because two people saved at the same moment.
/// </summary>
public sealed class ManyHandsAtOnceIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _firstMember = Guid.NewGuid();
    private Guid _gymId;
    private HttpClient _owner = default!;

    public ManyHandsAtOnceIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _firstMember, FeatureRegistry.BusinessPreset);
        _owner = CreateGymOwnerClient(gymId: _gymId);
    }

    private Task<HttpResponseMessage> AddMemberAsync(Guid userId) =>
        _owner.PostAsync($"api/v1/gyms/{_gymId}/members", new { userId });

    private async Task<IEnumerable<Guid>> RosterAsync()
    {
        using var scope = Factory.Services.CreateScope();
        var gym = await scope.ServiceProvider.GetRequiredService<IGymRepository>().GetByIdAsync(_gymId);
        return gym!.MemberIds.Select(m => m.Value);
    }

    [Fact]
    public async Task Everyone_the_desk_was_told_is_added_is_on_the_list()
    {
        var people = Enumerable.Range(0, 12).Select(_ => Guid.NewGuid()).ToList();

        var answers = await Task.WhenAll(people.Select(AddMemberAsync));

        answers.Select(a => a.StatusCode).Should().OnlyContain(
            s => s == HttpStatusCode.OK || s == HttpStatusCode.Conflict, "a clash is said out loud, not a server error");
        var added = people.Where((_, i) => answers[i].StatusCode == HttpStatusCode.OK);
        (await RosterAsync()).Should().BeEquivalentTo(added.Append(_firstMember));
    }

    // The account was made, then "try again" came back: reception never saw the first password.
    [Fact]
    public async Task New_members_added_at_the_same_moment_all_get_their_first_password_and_a_number()
    {
        var desk = CreateStaffClient(gymId: _gymId);

        var answers = await Task.WhenAll(Enumerable.Range(0, 4).Select(_ => desk.PostAsync("api/v1/identity/users/staff-create",
            new { firstName = "Sara", lastName = "Adel", phone = AccountSeed.NewPhone(), email = $"{Guid.NewGuid():N}@test.local" })));

        var added = await Task.WhenAll(answers.Select(a => a.DataAsync(HttpStatusCode.Created)));
        added.Should().OnlyContain(m => !string.IsNullOrEmpty(m.GetProperty("initialPassword").GetString()), "the desk has to pass it on");
        added.Select(m => m.GetProperty("memberNumber").GetString()).Should().OnlyHaveUniqueItems();
        (await RosterAsync()).Should().BeEquivalentTo(added.Select(m => m.GetProperty("userId").GetGuid()).Append(_firstMember));
    }

    [Fact]
    public async Task A_late_save_of_something_else_does_not_wipe_a_member_just_added()
    {
        var newMember = Guid.NewGuid();
        using var slow = Factory.Services.CreateScope();
        var gyms = slow.ServiceProvider.GetRequiredService<IGymRepository>();
        var gym = (await gyms.GetByIdAsync(_gymId))!;
        await AddMemberAsync(newMember).ShouldBeAsync(HttpStatusCode.OK);

        gym.UpdateBranding(new Branding("https://cdn.test/logo.png", "#112233", null, null));
        gyms.Update(gym);
        var save = () => slow.ServiceProvider.GetRequiredService<IGymsUnitOfWork>().SaveChangesAsync();

        (await save.Should().ThrowAsync<ConflictException>()).Which.Code.Should().Be("Gyms.ChangedMeanwhile.Conflict");
        (await RosterAsync()).Should().BeEquivalentTo(new[] { _firstMember, newMember });
    }

    [Fact]
    public async Task A_member_number_someone_else_has_is_refused_with_a_reason()
    {
        var numbered = $"api/v1/gyms/{_gymId}/members";
        await _owner.PostAsync(numbered, new { userId = Guid.NewGuid(), memberNumber = "77" }).ShouldBeAsync(HttpStatusCode.OK);

        var second = Guid.NewGuid();
        await _owner.PostAsync(numbered, new { userId = second, memberNumber = " 77 " }).ShouldBeAsync(HttpStatusCode.Conflict);

        (await RosterAsync()).Should().NotContain(second);
        await _owner.PostAsync(numbered, new { userId = second }).ShouldBeAsync(HttpStatusCode.OK);
        (await _owner.GetDataAsync($"{numbered}/{second}")).GetProperty("memberNumber").GetString().Should().Be("0078");
    }
}
