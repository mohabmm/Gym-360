using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Exceptions;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Modules.Identity.Infrastructure.Services;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace GymApp.Tests.Integration.Identity;

/// <summary>What still holds for accounts when something around them fails or two things happen at once.</summary>
public sealed class AccountSafetyNetIntegrationTests : BaseIntegrationTest
{
    public AccountSafetyNetIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private sealed class DeadCache : ICacheService
    {
        private static Exception Down => new InvalidOperationException("Redis is down");
        public Task<T?> GetAsync<T>(string key, CancellationToken cancellationToken = default) => throw Down;
        public Task SetAsync<T>(string key, T value, TimeSpan? expiration = null, CancellationToken cancellationToken = default) => throw Down;
        public Task RemoveAsync(string key, CancellationToken cancellationToken = default) => throw Down;
    }

    [Fact]
    public async Task A_suspended_account_stays_out_when_the_cache_is_down()
    {
        var suspended = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u => u.Suspend());
        var active = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var guard = new UserAccessGuard(
            new DeadCache(), GetService<IdentityDbContext>(), GetService<IOptions<JwtOptions>>(), NullLogger<UserAccessGuard>.Instance);

        await guard.MarkBlockedAsync(suspended.Id);

        (await guard.IsBlockedAsync(suspended.Id)).Should().BeTrue();
        (await guard.IsBlockedAsync(active.Id)).Should().BeFalse();
    }

    [Fact]
    public async Task Two_gyms_adding_the_same_person_at_once_leave_them_in_one()
    {
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var firstGym = Guid.NewGuid();
        using var first = Factory.Services.CreateScope();
        using var second = Factory.Services.CreateScope();
        await JoinAsync(first, person.Id, firstGym);
        await JoinAsync(second, person.Id, Guid.NewGuid());

        await SaveAsync(first);
        var late = () => SaveAsync(second);

        (await late.Should().ThrowAsync<ConflictException>()).Which.Code.Should().Be("User.AlreadyActiveInAnotherGym");
        (await AccountSeed.FindAsync(Factory.Services, person.Id))!.GymMemberships.Single().GymId.Should().Be(firstGym);
    }

    private static async Task JoinAsync(IServiceScope scope, Guid userId, Guid gymId)
    {
        var user = await scope.ServiceProvider.GetRequiredService<IUserRepository>().GetByIdAsync(userId);
        user!.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainee, MemberNumber = "0001" }).IsSuccess.Should().BeTrue();
    }

    private static Task SaveAsync(IServiceScope scope) =>
        scope.ServiceProvider.GetRequiredService<IIdentityUnitOfWork>().SaveChangesAsync();

    private sealed class Part(string name, Func<object> read) : IUserDataProvider
    {
        public string ModuleName => name;
        public Task<object> GetUserDataAsync(Guid userId, CancellationToken cancellationToken = default) => Task.FromResult(read());
    }

    [Fact]
    public async Task A_persons_data_copy_still_comes_when_one_part_fails_and_says_which()
    {
        var export = new DataExportService(
            [new Part("Gyms", () => "visits"), new Part("Billing", () => throw new InvalidOperationException("down"))],
            NullLogger<DataExportService>.Instance);

        var copy = await export.ExportUserDataAsync(Guid.NewGuid());

        copy.Data["Gyms"].Should().Be("visits");
        copy.Data["Billing"].Should().BeEquivalentTo(new { Error = "Data temporarily unavailable" });
    }
}
