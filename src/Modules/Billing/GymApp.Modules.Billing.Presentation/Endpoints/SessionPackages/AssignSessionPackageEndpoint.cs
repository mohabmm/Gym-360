using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.Commands.SessionPackages;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.SessionPackages;

internal sealed class AssignSessionPackageEndpoint : IEndpoint
{
    internal sealed record AssignSessionPackageRequest
    {
        public Guid GymId { get; init; }
        public Guid TrainerId { get; init; }
        public Guid MemberId { get; init; }
        public Guid TemplateId { get; init; }
        public DateTime? ExpiresAt { get; init; }
        public string? PaymentMethod { get; init; }
        public bool? NotPaidYet { get; init; }
        public decimal? PaidAmount { get; init; }
    }

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/billing/packages/assign", async (
            AssignSessionPackageRequest request,
            HttpContext httpContext,
            ISender sender) =>
        {
            // Who assigned the package is the signed-in staff member, never a value from the body.
            if (!UserContext.TryGetUserId(httpContext, out var assignedBy))
                return Results.Unauthorized();

            var command = new AssignSessionPackageCommand(
                request.GymId,
                request.TrainerId,
                request.MemberId,
                request.TemplateId,
                assignedBy,
                request.ExpiresAt,
                request.PaymentMethod) { NotPaidYet = request.NotPaidYet ?? false, PaidAmount = request.PaidAmount };

            var result = await sender.Send(command);

            return result.IsSuccess
                ? ApiResults.Created(result.Value, $"api/v1/billing/packages/{result.Value}")
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_staff")
        .WithSummary("Assign session package to member")
        .WithDescription("Creates a session package for a member based on a template, linking the trainer and optional expiry date. The assigning staff member is taken from the JWT. Rejected while the member has sessions left with a different coach (one coach at a time); renewing with the same coach is allowed. When `paymentMethod` is given, the package price is recorded as paid in the same transaction; `notPaidYet` says the money is still to come, so the package is listed as owed until it is recorded. `paidAmount` is what was received now when it is only a part of the price.")
        .WithTags("Billing")
        .Produces<ApiResponse<Guid>>(201)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(409);
    }
}
