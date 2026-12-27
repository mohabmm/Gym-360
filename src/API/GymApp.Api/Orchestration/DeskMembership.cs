using GymApp.Common.Application.Exceptions;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Commands.AddMember;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Identity.Application.Commands.LinkMemberToGym;
using GymApp.Modules.Identity.Domain.Enums;
using MediatR;

namespace GymApp.Api.Orchestration;

/// <summary>
/// Puts an account on the gym's member list for the front desk: the last step of adding a new member
/// and of bringing back an old one.
/// </summary>
internal sealed class DeskMembership
{
    private const int MaxAttempts = 5;

    private readonly IGymMemberDirectory _directory;
    private readonly IServiceScopeFactory _scopes;
    private readonly ITenantContext _tenant;

    public DeskMembership(IGymMemberDirectory directory, IServiceScopeFactory scopes, ITenantContext tenant)
    {
        _directory = directory;
        _scopes = scopes;
        _tenant = tenant;
    }

    internal sealed record NewMember(Guid GymId, Guid UserId, string? Section);

    /// <summary>Returns the member number the gym gave them.</summary>
    public async Task<Result<string>> JoinAsync(NewMember member, CancellationToken ct)
    {
        // AddMemberCommand is the authoritative path: it updates Gym.MemberIds (read by the membership
        // checks), gives a member number and publishes MemberAddedToGymIntegrationEvent.
        var added = await SendUntilSettledAsync(new AddMemberCommand(member.GymId, member.UserId, member.Section, MemberNumber: null), ct);
        if (added.IsFailure)
            return Result.Failure<string>(added.Error);

        var memberNumber = await _directory.GetMemberNumberAsync(member.GymId, member.UserId, ct) ?? string.Empty;

        // The event of the step before may be linking the same account at this very moment; whoever is
        // second then finds it linked.
        var linked = await SendUntilSettledAsync(
            new LinkMemberToGymCommand(member.UserId, member.GymId, UserRole.Trainee, member.Section, memberNumber), ct);
        return linked.IsFailure ? Result.Failure<string>(linked.Error) : Result.Success(memberNumber);
    }

    /// <summary>
    /// When somebody else saves the same gym or account at the same moment the step is tried again on
    /// how it is now: the account is already made, and an error here would hide its first password from
    /// reception for good.
    /// </summary>
    private async Task<Result> SendUntilSettledAsync(IRequest<Result> step, CancellationToken ct)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                return await SendOnceAsync(step, ct);
            }
            catch (ConflictException) when (attempt < MaxAttempts)
            {
                await Task.Delay(Random.Shared.Next(20, 60) * attempt, ct);
            }
        }
    }

    // In a scope of its own: the request's scope would keep the gym as it was first read.
    private async Task<Result> SendOnceAsync(IRequest<Result> step, CancellationToken ct)
    {
        using var scope = _scopes.CreateScope();
        scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
            .Set(_tenant.GymId, _tenant.SchemaPrefix, _tenant.IsOwnerScope);
        return await scope.ServiceProvider.GetRequiredService<ISender>().Send(step, ct);
    }
}
