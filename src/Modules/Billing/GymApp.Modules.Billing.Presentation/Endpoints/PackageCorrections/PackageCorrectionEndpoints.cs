using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Billing.Application.Commands.PackageCorrections;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackageCorrections;

/// <summary>A sale that was wrong, put right at the desk: what is left is cancelled, or only the price is corrected.</summary>
internal sealed class PackageCorrectionEndpoints : IEndpoint
{
    /// <param name="GivenBack">What the member is handed back; 0 or nothing when no money goes back.</param>
    /// <param name="PaymentId">The number the app gives that money before sending it.</param>
    /// <param name="SessionsLeft">How many sessions the question on the page said would be cancelled.</param>
    internal sealed record CancelRequest(
        string Reason, decimal? GivenBack = null, string? PaymentMethod = null, Guid? PaymentId = null, int? SessionsLeft = null);

    internal sealed record RefundRequest(Guid PaymentId, decimal Amount, string PaymentMethod);

    internal sealed record PriceRequest(decimal TotalPrice, string Reason);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        ForTheDesk(app.MapPost("api/v1/billing/packages/{packageId:guid}/cancel", CancelAsync))
            .WithSummary("Cancel what is left of a package sold by mistake")
            .WithDescription("The sessions taken stay counted and only they are still to be paid. `givenBack` is written down with the way it was given and is never more than was paid. 409 when sessions changed since the page (`sessionsLeft`), when the member's objection to a session waits for an answer, or when a colleague cancelled it already. The member and the coach are told.")
            .Produces<ApiResponse<Guid>>()
            .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict);

        ForTheDesk(app.MapPost("api/v1/billing/packages/{packageId:guid}/refunds", GiveBackAsync))
            .WithSummary("Give more money of a cancelled package back")
            .WithDescription("Never more than what is still kept of it. `paymentId` is given by the app: sent again, it is the same money.")
            .Produces<ApiResponse<Guid>>(StatusCodes.Status201Created);

        ForTheDesk(app.MapPost("api/v1/billing/packages/{packageId:guid}/price", CorrectPriceAsync))
            .WithSummary("Put right the total price of a package that goes on")
            .WithDescription("Not below what is written down as paid. The first price, who changed it and why stay on the package.")
            .Produces<ApiResponse<Guid>>();
    }

    private static RouteHandlerBuilder ForTheDesk(RouteHandlerBuilder route) => route
        .RequireAuthorization("gym_staff")
        .RequireFeature(FeatureKeys.PtPackages)
        .RequireMayCorrect()
        .WithTags("Billing")
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound);

    private static async Task<IResult> CancelAsync(Guid packageId, CancelRequest request, HttpContext http, ISender sender)
    {
        if (DeskPackage.Of(http, packageId) is not { } package)
            return GymContext.Required();

        var givenBack = request.GivenBack is null or 0m
            ? null
            : new MoneyReceived(request.PaymentId ?? Guid.Empty, request.GivenBack.Value, request.PaymentMethod ?? string.Empty);
        var result = await sender.Send(new CancelPackageCommand(package, request.Reason, givenBack, request.SessionsLeft));
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> GiveBackAsync(Guid packageId, RefundRequest request, HttpContext http, ISender sender)
    {
        if (DeskPackage.Of(http, packageId) is not { } package)
            return GymContext.Required();

        var money = new MoneyReceived(request.PaymentId, request.Amount, request.PaymentMethod);
        var result = await sender.Send(new GivePackageMoneyBackCommand(package, money));
        return result.IsSuccess
            ? ApiResults.Created(result.Value, $"api/v1/billing/packages/{packageId}/payments")
            : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> CorrectPriceAsync(Guid packageId, PriceRequest request, HttpContext http, ISender sender)
    {
        if (DeskPackage.Of(http, packageId) is not { } package)
            return GymContext.Required();

        var result = await sender.Send(new CorrectPackagePriceCommand(package, request.TotalPrice, request.Reason));
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }
}
