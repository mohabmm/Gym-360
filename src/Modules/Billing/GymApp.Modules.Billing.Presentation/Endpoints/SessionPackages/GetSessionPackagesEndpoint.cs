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
    /// <summary>What the caller asks to see, as it stands in the address.</summary>
    internal sealed class Filter
    {
        [FromHeader(Name = "X-Gym-Id")]
        public Guid? HeaderGymId { get; init; }

        [FromQuery(Name = "gymId")]
        public Guid? QueryGymId { get; init; }

        [FromQuery(Name = "trainerId")]
        public Guid? TrainerId { get; init; }

        [FromQuery(Name = "memberId")]
        public Guid? MemberId { get; init; }

        [FromQuery(Name = "status")]
        public string? Status { get; init; }

        [FromQuery(Name = "owes")]
        public bool? Owes { get; init; }

        [FromQuery(Name = "withLeft")]
        public bool? WithLeft { get; init; }

        public Guid Gym() => HeaderGymId ?? QueryGymId ?? Guid.Empty;
    }

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/billing/packages", ListAsync)
        .RequireAuthorization()
        .WithSummary("Get session packages")
        .WithDescription("Returns session packages for a gym, filterable by trainer, member, and status. Staff of the gym and platform admins see all; a trainer of the gym sees only packages they coach; others get 403. Staff also get `paidAmount` and `moneyState` (Free, Paid, PartPaid, NotPaid, NotRecorded), and `owes=true` lists only packages with money still to come; with `withLeft=true` also of people no longer in the gym (`memberLeft`).")
        .WithTags("Billing")
        .Produces<ApiResponse<List<SessionPackageDto>>>(200)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403);
    }

    private static async Task<IResult> ListAsync([AsParameters] Filter asked, HttpContext http, ISender sender)
    {
        if (asked.Gym() == Guid.Empty)
            return ApiResults.Problem(
                "GYM_CONTEXT_REQUIRED",
                "The X-Gym-Id header (or gymId query parameter) is required.",
                400);

        var (allowed, trainerFilter, seesMoney) = PackageListAccess.Resolve(http.User, asked.Gym(), asked.TrainerId);
        if (!allowed)
            return ApiResults.Problem("FORBIDDEN", "You are not allowed to see this gym's packages.", 403);

        var query = new GetSessionPackagesQuery(asked.Gym(), trainerFilter, asked.MemberId, asked.Status)
        {
            ForTheDesk = seesMoney,
            OnlyOwed = asked.Owes == true,
            WithWhoLeft = seesMoney && asked.WithLeft == true,
        };
        var result = await sender.Send(query);

        return result.IsSuccess
            ? ApiResults.Ok(result.Value)
            : ApiResults.Problem(result.Error);
    }
}
