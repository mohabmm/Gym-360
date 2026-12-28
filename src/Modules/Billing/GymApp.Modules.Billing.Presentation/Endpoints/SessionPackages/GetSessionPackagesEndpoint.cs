using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.SessionPackages;

internal sealed class GetSessionPackagesEndpoint : IEndpoint
{
    internal sealed record MoneyFilter(bool? Owes, bool? WithLeft);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/billing/packages", async (
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            [FromQuery(Name = "gymId")] Guid? queryGymId,
            Guid? trainerId,
            Guid? memberId,
            string? status,
            [AsParameters] MoneyFilter money,
            HttpContext http,
            ISender sender) =>
        {
            var resolved = headerGymId ?? queryGymId;
            if (resolved is null || resolved == Guid.Empty)
                return ApiResults.Problem(
                    "GYM_CONTEXT_REQUIRED",
                    "The X-Gym-Id header (or gymId query parameter) is required.",
                    400);

            var (allowed, trainerFilter, seesMoney) = PackageListAccess.Resolve(http.User, resolved.Value, trainerId);
            if (!allowed)
                return ApiResults.Problem("FORBIDDEN", "You are not allowed to see this gym's packages.", 403);

            var query = new GetSessionPackagesQuery(resolved.Value, trainerFilter, memberId, status)
            {
                ForTheDesk = seesMoney,
                OnlyOwed = money.Owes ?? false,
                WithWhoLeft = seesMoney && (money.WithLeft ?? false),
            };
            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization()
        .WithSummary("Get session packages")
        .WithDescription("Returns session packages for a gym, filterable by trainer, member, and status. Staff of the gym and platform admins see all; a trainer of the gym sees only packages they coach; others get 403. Staff also get `paidAmount` and `moneyState` (Free, Paid, PartPaid, NotPaid, NotRecorded), and `owes=true` lists only packages with money still to come; with `withLeft=true` also of people no longer in the gym (`memberLeft`).")
        .WithTags("Billing")
        .Produces<ApiResponse<List<SessionPackageDto>>>(200)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403);
    }
}
