using System.Security.Claims;
using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Queries.GetTrainerEarnings;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.TrainerEarnings;

internal sealed class GetTrainerEarningsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/billing/trainers/{trainerId:guid}/earnings",
            async (
                Guid trainerId,
                [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
                [FromQuery(Name = "gymId")] Guid? queryGymId,
                DateOnly? from,
                DateOnly? to,
                HttpContext httpContext,
                ISender sender) =>
            {
                // The owner and the manager see any coach's earnings; a coach sees only their own.
                if (!CanSeeEarnings(httpContext.User, trainerId))
                    return ApiResults.Problem("FORBIDDEN", "You can only see your own earnings.", 403);

                var resolved = headerGymId ?? queryGymId;
                if (resolved is null || resolved == Guid.Empty)
                    return ApiResults.Problem(
                        "GYM_CONTEXT_REQUIRED",
                        "The X-Gym-Id header (or gymId query parameter) is required.",
                        400);

                var query = new GetTrainerEarningsQuery(resolved.Value, trainerId, from, to);
                var result = await sender.Send(query);

                return result.IsSuccess
                    ? ApiResults.Ok(result.Value)
                    : ApiResults.Problem(result.Error);
            })
        .WithTags("Billing")
        .WithSummary("Get trainer earnings summary")
        .WithDescription("Returns the earnings summary for a trainer at a specific gym within the given date range. Trainers can only see their own earnings; the gym owner and manager can see any trainer's earnings (PRODUCT_SPEC 1.4: not reception).")
        .Produces<ApiResponse<TrainerEarningsSummaryDto>>(200)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .RequireAuthorization();
    }

    private static bool CanSeeEarnings(ClaimsPrincipal user, Guid trainerId) =>
        string.Equals(user.FindFirstValue("staffRole"), "owner", StringComparison.OrdinalIgnoreCase)
        || user.FindAll("staffSubRole").Any(c => c.Value.Equals("Owner", StringComparison.OrdinalIgnoreCase)
            || c.Value.Equals("Manager", StringComparison.OrdinalIgnoreCase))
        || !string.IsNullOrEmpty(user.FindFirstValue("adminRole"))
        || Guid.TryParse(
            user.FindFirstValue(ClaimTypes.NameIdentifier) ?? user.FindFirstValue("sub"),
            out var callerId) && callerId == trainerId;
}
