using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.DTOs;

namespace GymApp.Modules.Billing.Application.Queries.Analytics;

public sealed record GetGymPlansQuery() : IQuery<List<GymPlanDto>>;

internal sealed class GetGymPlansQueryHandler(IPlatformAnalyticsReader reader) : IQueryHandler<GetGymPlansQuery, List<GymPlanDto>>
{
    public async Task<Result<List<GymPlanDto>>> Handle(GetGymPlansQuery request, CancellationToken cancellationToken) =>
        Result.Success(await reader.GetGymPlansAsync(cancellationToken));
}
