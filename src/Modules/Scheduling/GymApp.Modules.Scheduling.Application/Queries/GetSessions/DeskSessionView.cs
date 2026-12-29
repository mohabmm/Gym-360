using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.Queries.GetSessions;

/// <summary>What the desk sees more of a session: the package it was counted in, and the name of who took it back.</summary>
internal sealed class DeskSessionView
{
    private readonly ISessionPackageLookup _packages;
    private readonly IUserDisplayLookup _users;

    public DeskSessionView(ISessionPackageLookup packages, IUserDisplayLookup users)
    {
        _packages = packages;
        _users = users;
    }

    public async Task<List<SessionDto>> ShowAsync(
        IReadOnlyList<Session> sessions, List<SessionDto> listed, CancellationToken cancellationToken)
    {
        var packages = await _packages.PackagesOfAsync(sessions.Select(s => s.Id).ToList(), cancellationToken);
        var takenBackBy = sessions.Where(s => s.TakenBackBy is not null).ToDictionary(s => s.Id, s => s.TakenBackBy!.Value);
        var names = takenBackBy.Count == 0
            ? new Dictionary<Guid, UserDisplay>()
            : await _users.GetDisplayNamesAsync(takenBackBy.Values.Distinct(), cancellationToken);

        string? WhoTookBack(Guid sessionId) =>
            takenBackBy.TryGetValue(sessionId, out var id) ? names.GetValueOrDefault(id)?.FullName : null;

        return listed
            .Select(s => s with
            {
                PackageId = packages.TryGetValue(s.Id, out var package) ? package : null,
                TakenBack = s.TakenBack is { } back ? back with { ByName = WhoTookBack(s.Id) } : null,
            })
            .ToList();
    }
}
