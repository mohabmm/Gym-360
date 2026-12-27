using GymApp.Modules.Communication.Application.Contracts;

namespace GymApp.Tests.Integration.Communication;

/// <summary>The phones that are signed in, when only one member has any.</summary>
internal sealed class PhonesOfOneMember(Guid member, IReadOnlyList<string> phones) : IFcmTokenStore
{
    public Task<IReadOnlyList<string>> GetTokensForUserAsync(Guid userId, CancellationToken ct = default) =>
        Task.FromResult(userId == member ? phones : []);

    public Task RegisterTokenAsync(Guid userId, string token, string platform, CancellationToken ct = default) => Task.CompletedTask;

    public Task RemoveTokenAsync(Guid userId, string token, CancellationToken ct = default) => Task.CompletedTask;
}
