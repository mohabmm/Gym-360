using GymApp.Common.Application.Exceptions;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Commands.AddMember;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Commands.LinkMemberToGym;
using GymApp.Modules.Identity.Application.Common;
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

    private readonly ISender _sender;
    private readonly IGymMemberDirectory _directory;
    private readonly IServiceScopeFactory _scopes;
    private readonly ITenantContext _tenant;
    private readonly IGymSeats _seats;

    public DeskMembership(ISender sender, IGymMemberDirectory directory, IServiceScopeFactory scopes, ITenantContext tenant, IGymSeats seats)
    {
        _sender = sender;
        _directory = directory;
        _scopes = scopes;
        _tenant = tenant;
        _seats = seats;
    }

    internal sealed record NewMember(Guid GymId, Guid UserId, string? Section);

    /// <summary>Room for one more member; asked before the account is made, so a refusal leaves nobody behind.</summary>
    public Task<Result> EnsureRoomAsync(Guid gymId, CancellationToken ct) => _seats.EnsureFreeAsync(gymId, GymSeat.Member, ct);

    /// <summary>Returns the member number the gym gave them.</summary>
    public async Task<Result<string>> JoinAsync(NewMember member, CancellationToken ct)
    {
        var added = await AddToGymAsync(member, ct);
        if (added.IsFailure)
            return Result.Failure<string>(added.Error);

        var memberNumber = await _directory.GetMemberNumberAsync(member.GymId, member.UserId, ct) ?? string.Empty;

        var linked = await _sender.Send(
            new LinkMemberToGymCommand(member.UserId, member.GymId, UserRole.Trainee, member.Section, memberNumber), ct);
        return linked.IsFailure ? Result.Failure<string>(linked.Error) : Result.Success(memberNumber);
    }

    /// <summary>
    /// AddMemberCommand is the authoritative path: it updates Gym.MemberIds (read by the membership
    /// checks), gives a member number and publishes MemberAddedToGymIntegrationEvent. When somebody else
    /// saves the gym at the same moment it is tried again on the gym as it is now: the account is
    /// already made, and an error here would hide its first password from reception for good.
    /// </summary>
    private async Task<Result> AddToGymAsync(NewMember member, CancellationToken ct)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                return await AddOnceAsync(member, ct);
            }
            catch (ConflictException) when (attempt < MaxAttempts)
            {
                await Task.Delay(Random.Shared.Next(20, 60) * attempt, ct);
            }
        }
    }

    // In a scope of its own: the request's scope would keep the gym as it was first read.
    private async Task<Result> AddOnceAsync(NewMember member, CancellationToken ct)
    {
        using var scope = _scopes.CreateScope();
        scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
            .Set(_tenant.GymId, _tenant.SchemaPrefix, _tenant.IsOwnerScope);
        return await scope.ServiceProvider.GetRequiredService<ISender>()
            .Send(new AddMemberCommand(member.GymId, member.UserId, member.Section, MemberNumber: null), ct);
    }
}
