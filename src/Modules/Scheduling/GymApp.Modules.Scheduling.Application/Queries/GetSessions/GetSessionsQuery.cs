using GymApp.Common.Application.Messaging;
using GymApp.Modules.Scheduling.Application.DTOs;

namespace GymApp.Modules.Scheduling.Application.Queries.GetSessions;

public sealed record GetSessionsQuery(
    Guid GymId,
    Guid? TrainerId,
    Guid? MemberId,
    DateOnly? From,
    DateOnly? To,
    string? Status,
    int Page,
    int PageSize,
    string? MemberConfirmation = null) : IQuery<PagedResponse<SessionDto>>
{
    /// <summary>Who reads the list. What only the staff may read is left out unless it is said to be them.</summary>
    public SessionReader Reader { get; init; } = SessionReader.Member;
}

public enum SessionReader
{
    Member,
    Coach,
    Desk,
}
