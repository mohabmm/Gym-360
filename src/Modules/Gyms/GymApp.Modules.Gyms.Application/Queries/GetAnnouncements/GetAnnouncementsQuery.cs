using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.DTOs;

namespace GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;

/// <param name="IncludeDrafts">Only for the gym's staff: also list what is not published.</param>
public sealed record GetAnnouncementsQuery(
    Guid GymId,
    int Page,
    int PageSize,
    bool IncludeDrafts) : IQuery<PagedResponse<AnnouncementDto>>;
